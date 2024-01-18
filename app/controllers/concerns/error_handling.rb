# frozen_string_literal: true

# Translates domain errors to HTTP responses.
#
# Centralizing error handling here keeps controllers clean
# and ensures consistent error response format.
#
module ErrorHandling
  extend ActiveSupport::Concern

  included do
    rescue_from DomainErrors::AuthorizationError, with: :handle_authorization_error
    rescue_from DomainErrors::OrganizationsNotFoundError, with: :handle_not_found
    rescue_from DomainErrors::ReportNotFoundError, with: :handle_not_found
    rescue_from DomainErrors::ValidationError, with: :handle_validation_error
    rescue_from DomainErrors::ImmutabilityViolationError, with: :handle_immutability_error
    rescue_from ActiveRecord::RecordNotFound, with: :handle_record_not_found
  end

  private

  def handle_authorization_error(error)
    # Log authorization failures for security monitoring
    Rails.logger.warn(
      "Authorization failed: user=#{error.user_id} action=#{error.action} " \
      "unauthorized_orgs=#{error.unauthorized_organization_ids.join(',')}"
    )

    render json: {
      error: "Not authorized",
      code: "authorization_failed",
      details: {
        action: error.action,
        # Don't expose which orgs are unauthorized in production
        message: "You do not have access to perform this action"
      }
    }, status: :forbidden
  end

  def handle_not_found(error)
    render json: {
      error: "Resource not found",
      code: "not_found",
      details: error.details
    }, status: :not_found
  end

  def handle_validation_error(error)
    render json: {
      error: "Validation failed",
      code: "validation_failed",
      details: error.errors
    }, status: :unprocessable_entity
  end

  def handle_immutability_error(error)
    # This should never happen in normal operation.
    # Log as error for investigation.
    Rails.logger.error("Immutability violation attempted: #{error.message}")

    render json: {
      error: "Operation not permitted",
      code: "immutable_record"
    }, status: :forbidden
  end

  def handle_record_not_found(_error)
    render json: {
      error: "Resource not found",
      code: "not_found"
    }, status: :not_found
  end
end
