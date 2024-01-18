# frozen_string_literal: true

require "rails_helper"

RSpec.describe Reports::ReportPolicy do
  let(:user) { create(:user) }
  let(:org1) { create(:organization) }
  let(:org2) { create(:organization) }
  let(:org3) { create(:organization) }

  before do
    create(:membership, user: user, organization: org1)
    create(:membership, user: user, organization: org2)
  end

  describe "#can?(:create)" do
    context "when user has access to all target organizations" do
      it "returns true" do
        policy = described_class.new(user, organizations: [org1, org2])
        expect(policy.can?(:create)).to be true
      end
    end

    context "when user lacks access to one organization" do
      it "returns false" do
        policy = described_class.new(user, organizations: [org1, org3])
        expect(policy.can?(:create)).to be false
      end
    end

    context "when organizations list is empty" do
      it "returns false" do
        policy = described_class.new(user, organizations: [])
        expect(policy.can?(:create)).to be false
      end
    end
  end

  describe "#can?(:read)" do
    let(:report) { create(:report, organizations: [org1]) }

    context "when user has access to at least one owning organization" do
      it "returns true" do
        policy = described_class.new(user, report: report)
        expect(policy.can?(:read)).to be true
      end
    end

    context "when user has no access to any owning organization" do
      let(:report) { create(:report, organizations: [org3]) }

      it "returns false" do
        policy = described_class.new(user, report: report)
        expect(policy.can?(:read)).to be false
      end
    end
  end

  describe "#can?(:update)" do
    let(:report) { create(:report, :draft, organizations: [org1]) }

    context "when report is editable and user has access to all involved orgs" do
      it "returns true for same organizations" do
        policy = described_class.new(user, report: report, organizations: [org1])
        expect(policy.can?(:update)).to be true
      end

      it "returns true when adding organizations user has access to" do
        policy = described_class.new(user, report: report, organizations: [org1, org2])
        expect(policy.can?(:update)).to be true
      end
    end

    context "when trying to add organization user lacks access to" do
      it "returns false" do
        policy = described_class.new(user, report: report, organizations: [org1, org3])
        expect(policy.can?(:update)).to be false
      end
    end

    context "when report is not editable" do
      let(:report) { create(:report, :submitted, organizations: [org1]) }

      it "returns false" do
        policy = described_class.new(user, report: report, organizations: [org1])
        expect(policy.can?(:update)).to be false
      end
    end
  end

  describe "#can?(:delete)" do
    context "when user has access to all owning organizations" do
      let(:report) { create(:report, :draft, organizations: [org1, org2]) }

      it "returns true" do
        policy = described_class.new(user, report: report)
        expect(policy.can?(:delete)).to be true
      end
    end

    context "when user lacks access to one owning organization" do
      let(:report) { create(:report, :draft, organizations: [org1, org3]) }

      it "returns false" do
        policy = described_class.new(user, report: report)
        expect(policy.can?(:delete)).to be false
      end
    end

    context "when report is not editable" do
      let(:report) { create(:report, :submitted, organizations: [org1]) }

      it "returns false" do
        policy = described_class.new(user, report: report)
        expect(policy.can?(:delete)).to be false
      end
    end
  end

  describe "#authorize!" do
    context "when authorized" do
      it "returns nil without raising" do
        policy = described_class.new(user, organizations: [org1])
        expect { policy.authorize!(:create) }.not_to raise_error
      end
    end

    context "when unauthorized" do
      it "raises AuthorizationError with details" do
        policy = described_class.new(user, organizations: [org1, org3])

        expect { policy.authorize!(:create) }.to raise_error(DomainErrors::AuthorizationError) do |error|
          expect(error.user_id).to eq(user.id)
          expect(error.action).to eq(:create)
          expect(error.unauthorized_organization_ids).to eq([org3.id])
        end
      end
    end
  end
end
