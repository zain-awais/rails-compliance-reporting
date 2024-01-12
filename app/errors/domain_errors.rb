# frozen_string_literal: true

module DomainErrors
  # Base class for all domain errors. Allows rescue-by-category.
  class BaseError < StandardError
    attr_reader :details

    def initialize(message, details: {})
      @details = details
      super(message)
    end
  end

  # Raised when a user lacks permission for an action.
  # Contains information about which organizations failed authorization.
  class AuthorizationError < BaseError
    attr_reader :user_id, :action, :unauthorized_organization_ids

    def initialize(user_id:, action:, unauthorized_organization_ids:)
      @user_id = user_id
      @action = action
      @unauthorized_organization_ids = unauthorized_organization_ids

      message = "User #{user_id} not authorized to #{action}. " \
                "Missing access to organizations: #{unauthorized_organization_ids.join(', ')}"

      super(message, details: {
        user_id: user_id,
        action: action,
        unauthorized_organization_ids: unauthorized_organization_ids
      })
    end
  end

  # Raised when required organizations are not found.
  class OrganizationsNotFoundError < BaseError
    attr_reader :missing_ids

    def initialize(missing_ids:)
      @missing_ids = missing_ids

      super(
        "Organizations not found: #{missing_ids.join(', ')}",
        details: { missing_ids: missing_ids }
      )
    end
  end

  # Raised when report validation fails before persistence.
  class ValidationError < BaseError
    attr_reader :errors

    def initialize(errors:)
      @errors = errors

      super(
        "Validation failed: #{errors.full_messages.join(', ')}",
        details: { errors: errors.to_hash }
      )
    end
  end

  # Raised when attempting to modify an immutable record.
  class ImmutabilityViolationError < BaseError
    def initialize(record_class:, record_id:)
      super(
        "Cannot modify immutable #{record_class} record #{record_id}",
        details: { record_class: record_class.to_s, record_id: record_id }
      )
    end
  end

  # Raised when a report is not found.
  class ReportNotFoundError < BaseError
    def initialize(report_id:)
      super(
        "Report not found: #{report_id}",
        details: { report_id: report_id }
      )
    end
  end
end
