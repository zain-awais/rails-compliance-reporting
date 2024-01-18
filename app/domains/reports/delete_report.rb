# frozen_string_literal: true

module Reports
  # Deletes a report and all its ownerships.
  #
  # Authorization requires access to ALL organizations that own the report.
  # Partial access results in denial.
  #
  # Audit logs are created BEFORE deletion to capture the final state.
  # The report_id is preserved in audit metadata after the report is deleted.
  #
  # Usage:
  #   result = DeleteReport.call(actor: current_user, report_id: 123)
  #
  class DeleteReport
    attr_reader :actor, :report_id

    def initialize(actor:, report_id:)
      @actor = actor
      @report_id = report_id
    end

    def self.call(...)
      new(...).call
    end

    def call
      report = find_report!
      organizations = report.organizations.to_a
      authorize!(report)

      # Capture state before deletion for audit
      deletion_metadata = build_deletion_metadata(report, organizations)

      ApplicationRecord.transaction do
        # Log audit BEFORE deletion so we have complete information
        log_deletion_audit!(report, organizations, deletion_metadata)

        # Remove ownerships first (report has dependent: :destroy on ownerships,
        # but we do it explicitly for clarity)
        report.report_ownerships.destroy_all

        # Delete the report
        report.destroy!
      end

      Result.new(success: true, deleted_report_id: report_id)
    end

    private

    def find_report!
      Report.find_by(id: report_id) ||
        raise(DomainErrors::ReportNotFoundError.new(report_id: report_id))
    end

    def authorize!(report)
      policy = ReportPolicy.new(actor, report: report, organizations: report.organizations)
      policy.authorize!(:delete)
    end

    def build_deletion_metadata(report, organizations)
      {
        deleted_report_id: report.id,
        title: report.title,
        status: report.status,
        organization_ids: organizations.map(&:id),
        organization_names: organizations.map(&:name),
        created_at: report.created_at.iso8601,
        content_length: report.content&.body&.to_plain_text&.length || 0
      }
    end

    def log_deletion_audit!(report, organizations, metadata)
      Audits::AuditLogger.log(
        actor: actor,
        action: "report.deleted",
        auditable: report,
        organizations: organizations,
        metadata: metadata
      )
    end

    class Result
      attr_reader :success, :deleted_report_id
      alias_method :success?, :success

      def initialize(success:, deleted_report_id:)
        @success = success
        @deleted_report_id = deleted_report_id
      end
    end
  end
end
