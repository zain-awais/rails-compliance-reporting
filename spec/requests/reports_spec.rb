# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Reports API" do
  let(:user) { create(:user) }
  let(:org1) { create(:organization) }
  let(:org2) { create(:organization) }
  let(:headers) { { "Authorization" => "Bearer #{user.id}" } }

  before do
    create(:membership, user: user, organization: org1)
    create(:membership, user: user, organization: org2)
  end

  describe "POST /reports" do
    context "with valid parameters" do
      let(:params) do
        {
          report: {
            title: "Q4 Compliance Report",
            content: "<p>Report content here</p>",
            organization_ids: [org1.id, org2.id]
          }
        }
      end

      it "creates the report" do
        post "/reports", params: params, headers: headers, as: :json

        expect(response).to have_http_status(:created)

        json = response.parsed_body
        expect(json["title"]).to eq("Q4 Compliance Report")
        expect(json["organizations"].map { |o| o["id"] }).to contain_exactly(org1.id, org2.id)
      end

      it "creates audit logs for each organization" do
        expect {
          post "/reports", params: params, headers: headers, as: :json
        }.to change(Audits::AuditLog, :count).by(2)
      end
    end

    context "when user lacks access to an organization" do
      let(:unauthorized_org) { create(:organization) }
      let(:params) do
        {
          report: {
            title: "Test",
            content: "Content",
            organization_ids: [org1.id, unauthorized_org.id]
          }
        }
      end

      it "returns forbidden" do
        post "/reports", params: params, headers: headers, as: :json

        expect(response).to have_http_status(:forbidden)
        expect(response.parsed_body["code"]).to eq("authorization_failed")
      end

      it "does not create the report" do
        expect {
          post "/reports", params: params, headers: headers, as: :json
        }.not_to change(Reports::Report, :count)
      end
    end

    context "without authentication" do
      it "returns unauthorized" do
        post "/reports", params: { report: { title: "Test" } }, as: :json

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET /reports" do
    let!(:accessible_report) { create(:report, title: "Accessible", organizations: [org1]) }
    let!(:inaccessible_report) { create(:report, title: "Hidden", organizations: [create(:organization)]) }

    it "returns only accessible reports" do
      get "/reports", headers: headers, as: :json

      expect(response).to have_http_status(:ok)

      titles = response.parsed_body["reports"].map { |r| r["title"] }
      expect(titles).to include("Accessible")
      expect(titles).not_to include("Hidden")
    end

    context "with search query" do
      let!(:matching_report) do
        create(:report, title: "Special Report", content: "<p>compliance violation found</p>", organizations: [org1])
      end

      it "searches report content" do
        get "/reports", params: { q: "compliance violation" }, headers: headers, as: :json

        titles = response.parsed_body["reports"].map { |r| r["title"] }
        expect(titles).to include("Special Report")
      end
    end
  end

  describe "PATCH /reports/:id" do
    let!(:report) { create(:report, :draft, title: "Original", organizations: [org1]) }

    context "when authorized" do
      it "updates the report" do
        patch "/reports/#{report.id}",
              params: { report: { title: "Updated Title" } },
              headers: headers,
              as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["title"]).to eq("Updated Title")
      end

      it "creates audit log" do
        expect {
          patch "/reports/#{report.id}",
                params: { report: { title: "Updated" } },
                headers: headers,
                as: :json
        }.to change(Audits::AuditLog, :count)
      end
    end

    context "when adding unauthorized organization" do
      let(:unauthorized_org) { create(:organization) }

      it "returns forbidden" do
        patch "/reports/#{report.id}",
              params: { report: { organization_ids: [org1.id, unauthorized_org.id] } },
              headers: headers,
              as: :json

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "DELETE /reports/:id" do
    let!(:report) { create(:report, :draft, organizations: [org1]) }

    context "when authorized" do
      it "deletes the report" do
        expect {
          delete "/reports/#{report.id}", headers: headers, as: :json
        }.to change(Reports::Report, :count).by(-1)

        expect(response).to have_http_status(:ok)
      end

      it "creates deletion audit log before deletion" do
        delete "/reports/#{report.id}", headers: headers, as: :json

        audit_log = Audits::AuditLog.find_by(action: "report.deleted")
        expect(audit_log.metadata["deleted_report_id"]).to eq(report.id)
      end
    end

    context "when user lacks access to owning organization" do
      let(:other_org) { create(:organization) }
      let!(:inaccessible_report) { create(:report, :draft, organizations: [other_org]) }

      it "returns forbidden" do
        delete "/reports/#{inaccessible_report.id}", headers: headers, as: :json

        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
