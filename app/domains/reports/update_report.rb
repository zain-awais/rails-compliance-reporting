# frozen_string_literal: true

module Reports
  # Updates an existing report, optionally modifying organization ownership.
  #
  # Authorization requires access to:
  # - All organizations currently owning the report
  # - All organizations being added to ownership
  #
  # Organization ownership changes are logged as separate audit events.
  #
  # Usage:
  #   result = UpdateReport.call(
  #     actor: current_user,
  #     report_id: 123,
  #     title: "Updated Title",
  #     content: "<p>New content</p>",
  #     organization_ids: [1, 2, 4]  # Removes org 3, adds org 4
  #   )
  #
  class UpdateReport
    attr_reader :actor, :report_id, :attributes, :organization_ids

    def initialize(actor:, report_id:, organization_ids: nil, **attributes)
      @actor = actor
      @report_id = report_id
      @attributes = attributes.slice(:title, :content, :status)
      @organization_ids = organization_ids&.map(&:to_i)&.uniq
    end

    def self.call(...)
      new(...).call
    end

    def call
      report = find_report!
      new_organizations = resolve_organizations! if organization_ids
      authorize!(report, new_organizations)

      ApplicationRecord.transaction do
        update_report!(report)
        update_ownerships!(report, new_organizations) if organization_ids
        log_audit!(report)
      end

      Result.new(report: report.reload, success: true)
    end

    private

    def find_report!
      Report.find_by(id: report_id) ||
        raise(DomainErrors::ReportNotFoundError.new(report_id: report_id))
    end

    def resolve_organizations!
      return [] if organization_ids.nil? || organization_ids.empty?

      orgs = Organizations::Organization.where(id: organization_ids).to_a

      if orgs.size != organization_ids.size
        found_ids = orgs.map(&:id)
        missing_ids = organization_ids - found_ids
        raise DomainErrors::OrganizationsNotFoundError.new(missing_ids: missing_ids)
      end

      orgs
    end

    def authorize!(report, new_organizations)
      # For update, we need access to all involved organizations
      all_organizations = if new_organizations
        current_orgs = report.organizations.to_a
        (current_orgs + new_organizations).uniq(&:id)
      else
        report.organizations.to_a
      end

      policy = ReportPolicy.new(actor, report: report, organizations: all_organizations)
      policy.authorize!(:update)
    end

    def update_report!(report)
      report.title = attributes[:title] if attributes.key?(:title)
      report.content = attributes[:content] if attributes.key?(:content)
      report.status = attributes[:status] if attributes.key?(:status)

      unless report.valid?
        raise DomainErrors::ValidationError.new(errors: report.errors)
      end

      report.save!
    end

    def update_ownerships!(report, new_organizations)
      current_org_ids = report.organization_ids
      new_org_ids = new_organizations.map(&:id)

      orgs_to_add = new_organizations.reject { |org| current_org_ids.include?(org.id) }
      org_ids_to_remove = current_org_ids - new_org_ids

      # Add new ownerships
      orgs_to_add.each do |org|
        ReportOwnership.create!(report: report, organization: org)
        log_ownership_added!(report, org)
      end

      # Remove old ownerships
      if org_ids_to_remove.any?
        removed_orgs = Organizations::Organization.where(id: org_ids_to_remove).to_a

        ReportOwnership.where(report: report, organization_id: org_ids_to_remove).destroy_all

        removed_orgs.each do |org|
          log_ownership_removed!(report, org)
        end
      end
    end

    def log_audit!(report)
      Audits::AuditLogger.log(
        actor: actor,
        action: "report.updated",
        auditable: report,
        organizations: report.organizations.reload,
        metadata: {
          title: report.title,
          status: report.status,
          updated_attributes: attributes.keys
        }
      )
    end

    def log_ownership_added!(report, organization)
      Audits::AuditLogger.log_single(
        actor: actor,
        action: "report.ownership_added",
        auditable: report,
        organization: organization,
        metadata: { organization_id: organization.id, organization_name: organization.name }
      )
    end

    def log_ownership_removed!(report, organization)
      Audits::AuditLogger.log_single(
        actor: actor,
        action: "report.ownership_removed",
        auditable: report,
        organization: organization,
        metadata: { organization_id: organization.id, organization_name: organization.name }
      )
    end

    class Result
      attr_reader :report, :success
      alias_method :success?, :success

      def initialize(report:, success:)
        @report = report
        @success = success
      end
    end
  end
end
