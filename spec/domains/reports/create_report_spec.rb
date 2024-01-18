# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::CreateReport do
  let(:user) { create(:user) }
  let(:org1) { create(:organization) }
  let(:org2) { create(:organization) }

  before do
    create(:membership, user: user, organization: org1)
    create(:membership, user: user, organization: org2)
  end

  describe ".call" do
    context "when user has access to all organizations" do
      it "creates the report" do
        result = described_class.call(
          actor: user,
          title: "Q4 Compliance Report",
          content: "<p>Test content</p>",
          organization_ids: [org1.id, org2.id]
        )

        expect(result).to be_success
        expect(result.report).to be_persisted
        expect(result.report.title).to eq("Q4 Compliance Report")
      end

      it "creates ownership records for each organization" do
        result = described_class.call(
          actor: user,
          title: "Test",
          content: "Content",
          organization_ids: [org1.id, org2.id]
        )

        expect(result.report.organizations).to contain_exactly(org1, org2)
      end

      it "creates audit logs for each organization" do
        expect {
          described_class.call(
            actor: user,
            title: "Test",
            content: "Content",
            organization_ids: [org1.id, org2.id]
          )
        }.to change(Audits::AuditLog, :count).by(2)

        audit_logs = Audits::AuditLog.last(2)
        expect(audit_logs.map(&:organization_id)).to contain_exactly(org1.id, org2.id)
        expect(audit_logs.map(&:action).uniq).to eq(["report.created"])
      end

      it "stores actor email in audit logs for immutability" do
        result = described_class.call(
          actor: user,
          title: "Test",
          content: "Content",
          organization_ids: [org1.id]
        )

        audit_log = Audits::AuditLog.last
        expect(audit_log.actor_email).to eq(user.email)
      end
    end

    context "when user lacks access to one organization" do
      let(:unauthorized_org) { create(:organization) }

      it "raises AuthorizationError before any writes" do
        expect {
          described_class.call(
            actor: user,
            title: "Test",
            content: "Content",
            organization_ids: [org1.id, unauthorized_org.id]
          )
        }.to raise_error(DomainErrors::AuthorizationError) do |error|
          expect(error.unauthorized_organization_ids).to eq([unauthorized_org.id])
        end
      end

      it "does not create report" do
        expect {
          described_class.call(
            actor: user,
            title: "Test",
            content: "Content",
            organization_ids: [org1.id, unauthorized_org.id]
          ) rescue nil
        }.not_to change(Reports::Report, :count)
      end

      it "does not create audit logs" do
        expect {
          described_class.call(
            actor: user,
            title: "Test",
            content: "Content",
            organization_ids: [org1.id, unauthorized_org.id]
          ) rescue nil
        }.not_to change(Audits::AuditLog, :count)
      end
    end

    context "when organization does not exist" do
      it "raises OrganizationsNotFoundError" do
        expect {
          described_class.call(
            actor: user,
            title: "Test",
            content: "Content",
            organization_ids: [org1.id, 999999]
          )
        }.to raise_error(DomainErrors::OrganizationsNotFoundError) do |error|
          expect(error.missing_ids).to eq([999999])
        end
      end
    end

    context "when report validation fails" do
      it "raises ValidationError" do
        expect {
          described_class.call(
            actor: user,
            title: "", # Invalid: blank title
            content: "Content",
            organization_ids: [org1.id]
          )
        }.to raise_error(DomainErrors::ValidationError)
      end

      it "rolls back any partial writes" do
        expect {
          described_class.call(
            actor: user,
            title: "",
            content: "Content",
            organization_ids: [org1.id]
          ) rescue nil
        }.not_to change(Reports::Report, :count)
      end
    end

    context "transaction atomicity" do
      it "rolls back all changes if audit log fails" do
        # Simulate audit log failure
        allow(Audits::AuditLogger).to receive(:log).and_raise(ActiveRecord::RecordInvalid)

        expect {
          described_class.call(
            actor: user,
            title: "Test",
            content: "Content",
            organization_ids: [org1.id]
          ) rescue nil
        }.not_to change(Reports::Report, :count)
      end
    end
  end
end
