# frozen_string_literal: true

module Reports
  # Creates a report with ownership across multiple organizations.
  #
  # Authorization is enforced BEFORE any database writes.
  # Audit logs are created within the same transaction as the report.
  #
  # Failure modes:
  # - AuthorizationError: User lacks access to one or more target organizations
  # - OrganizationsNotFoundError: Provided organization IDs don't exist
  # - ValidationError: Report attributes fail model validations
  #
  # Usage:
  #   result = CreateReport.call(
  #     actor: current_user,
  #     title: "Q4 Compliance Report",
  #     content: "<p>Report content...</p>",
  #     organization_ids: [1, 2, 3]
  #   )
  #   result.report  # The created report
  #
  class CreateReport
    attr_reader :actor, :title, :content, :status, :organization_ids

    def initialize(actor:, title:, content:, organization_ids:, status: "draft")
      @actor = actor
      @title = title
      @content = content
      @status = status
      @organization_ids = Array(organization_ids).map(&:to_i).uniq
    end

    def self.call(...)
      new(...).call
    end

    def call
      organizations = resolve_organizations!
      authorize!(organizations)

      report = nil

      ApplicationRecord.transaction do
        report = persist_report!
        create_ownerships!(report, organizations)
        log_audit!(report, organizations)
      end

      Result.new(report: report, success: true)
    end

    private

    def resolve_organizations!
      orgs = Organizations::Organization.where(id: organization_ids).to_a

      if orgs.size != organization_ids.size
        found_ids = orgs.map(&:id)
        missing_ids = organization_ids - found_ids

        raise DomainErrors::OrganizationsNotFoundError.new(missing_ids: missing_ids)
      end

      orgs
    end

    def authorize!(organizations)
      policy = ReportPolicy.new(actor, organizations: organizations)
      policy.authorize!(:create)
    end

    def persist_report!
      report = Report.new(
        title: title,
        status: status
      )
      report.content = content

      unless report.valid?
        raise DomainErrors::ValidationError.new(errors: report.errors)
      end

      report.save!
      report
    end

    def create_ownerships!(report, organizations)
      organizations.each do |org|
        ReportOwnership.create!(report: report, organization: org)
      end
    end

    def log_audit!(report, organizations)
      Audits::AuditLogger.log(
        actor: actor,
        action: "report.created",
        auditable: report,
        organizations: organizations,
        metadata: {
          title: report.title,
          status: report.status,
          organization_ids: organizations.map(&:id)
        }
      )
    end

    # Simple result object for operation outcome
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
