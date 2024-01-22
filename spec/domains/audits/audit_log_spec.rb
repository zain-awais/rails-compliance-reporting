# frozen_string_literal: true

require "rails_helper"

RSpec.describe Audits::AuditLog do
  let(:user) { create(:user) }
  let(:organization) { create(:organization) }
  let(:report) { create(:report, organizations: [organization]) }

  describe "immutability" do
    let!(:audit_log) do
      described_class.create!(
        actor: user,
        actor_email: user.email,
        action: "report.created",
        auditable: report,
        organization: organization,
        metadata: { title: report.title }
      )
    end

    it "marks record as readonly after find" do
      found_log = described_class.find(audit_log.id)
      expect(found_log).to be_readonly
    end

    it "raises ImmutabilityViolationError on update" do
      expect {
        audit_log.update(action: "report.updated")
      }.to raise_error(DomainErrors::ImmutabilityViolationError)
    end

    it "raises ImmutabilityViolationError on update!" do
      expect {
        audit_log.update!(action: "report.updated")
      }.to raise_error(DomainErrors::ImmutabilityViolationError)
    end

    it "raises ImmutabilityViolationError on destroy" do
      expect {
        audit_log.destroy
      }.to raise_error(DomainErrors::ImmutabilityViolationError)
    end

    it "raises ImmutabilityViolationError on destroy!" do
      expect {
        audit_log.destroy!
      }.to raise_error(DomainErrors::ImmutabilityViolationError)
    end
  end

  describe "validations" do
    it "requires action to be a valid action" do
      log = described_class.new(
        actor: user,
        actor_email: user.email,
        action: "invalid.action",
        auditable: report,
        organization: organization
      )

      expect(log).not_to be_valid
      expect(log.errors[:action]).to include(/is not included/)
    end

    it "requires actor_email" do
      log = described_class.new(
        actor: user,
        actor_email: nil,
        action: "report.created",
        auditable: report,
        organization: organization
      )

      expect(log).not_to be_valid
      expect(log.errors[:actor_email]).to include("can't be blank")
    end
  end

  describe "scopes" do
    let!(:log1) do
      described_class.create!(
        actor: user,
        actor_email: user.email,
        action: "report.created",
        auditable: report,
        organization: organization
      )
    end

    let(:other_org) { create(:organization) }
    let(:other_report) { create(:report, organizations: [other_org]) }
    let!(:log2) do
      described_class.create!(
        actor: user,
        actor_email: user.email,
        action: "report.updated",
        auditable: other_report,
        organization: other_org
      )
    end

    describe ".for_organization" do
      it "returns only logs for the specified organization" do
        logs = described_class.for_organization(organization)
        expect(logs).to contain_exactly(log1)
      end
    end

    describe ".by_action" do
      it "filters by action" do
        logs = described_class.by_action("report.created")
        expect(logs).to contain_exactly(log1)
      end
    end

    describe ".for_auditable" do
      it "returns logs for specific record" do
        logs = described_class.for_auditable(report)
        expect(logs).to contain_exactly(log1)
      end
    end
  end
end
