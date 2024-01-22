# frozen_string_literal: true

module Audits
  # Handles creation of audit log entries with fan-out to multiple organizations.
  #
  # Each organization receives its own audit log entry for compliance isolation.
  # This enables:
  # - Per-organization audit queries without cross-tenant data exposure
  # - Independent retention policies per organization
  # - Regulatory review scoped to single organization
  #
  # Usage:
  #   AuditLogger.log(
  #     actor: current_user,
  #     action: "report.created",
  #     auditable: report,
  #     organizations: [org1, org2],
  #     metadata: { title: report.title }
  #   )
  #
  class AuditLogger
    class << self
      # Create audit log entries for each organization.
      # Must be called within a transaction to ensure atomicity with the audited action.
      def log(actor:, action:, auditable:, organizations:, metadata: {})
        validate_inputs!(actor: actor, action: action, auditable: auditable, organizations: organizations)

        organizations.each do |organization|
          create_audit_log(
            actor: actor,
            action: action,
            auditable: auditable,
            organization: organization,
            metadata: metadata
          )
        end
      end

      # Convenience method for logging a single organization's audit.
      def log_single(actor:, action:, auditable:, organization:, metadata: {})
        log(
          actor: actor,
          action: action,
          auditable: auditable,
          organizations: [organization],
          metadata: metadata
        )
      end

      private

      def validate_inputs!(actor:, action:, auditable:, organizations:)
        raise ArgumentError, "actor is required" if actor.nil?
        raise ArgumentError, "action is required" if action.blank?
        raise ArgumentError, "auditable is required" if auditable.nil?
        raise ArgumentError, "organizations cannot be empty" if organizations.empty?

        unless AuditLog::ACTIONS.include?(action)
          raise ArgumentError, "invalid action: #{action}. Valid actions: #{AuditLog::ACTIONS.join(', ')}"
        end
      end

      def create_audit_log(actor:, action:, auditable:, organization:, metadata:)
        AuditLog.create!(
          actor: actor,
          actor_email: actor.email,
          action: action,
          auditable: auditable,
          organization: organization,
          metadata: build_metadata(auditable, metadata)
        )
      end

      def build_metadata(auditable, custom_metadata)
        base_metadata = {
          auditable_class: auditable.class.name,
          recorded_at: Time.current.iso8601
        }

        # Include auditable attributes if it responds to relevant methods
        if auditable.respond_to?(:attributes)
          base_metadata[:snapshot] = sanitize_attributes(auditable.attributes)
        end

        base_metadata.merge(custom_metadata)
      end

      # Remove sensitive or unnecessary attributes from the snapshot
      def sanitize_attributes(attributes)
        attributes.except(
          "password_digest",
          "reset_password_token",
          "confirmation_token"
        )
      end
    end
  end
end
