# frozen_string_literal: true

# Read-only access to audit logs for compliance review.
#
# Audit logs are scoped to organizations the user has access to.
# No create, update, or delete endpoints exist by design.
#
class AuditLogsController < ApplicationController
  before_action :require_authentication

  # GET /audit_logs
  # Query params:
  #   organization_id - Required. Scope to specific organization.
  #   action - Filter by action type
  #   actor_id - Filter by who performed the action
  #   since - ISO8601 timestamp, only logs after this time
  #   until - ISO8601 timestamp, only logs before this time
  #
  def index
    validate_organization_access!

    logs = Audits::AuditLog
      .for_organization(organization)
      .includes(:actor, :organization)
      .recent

    logs = apply_filters(logs)
    logs = logs.limit(pagination_limit).offset(pagination_offset)

    render json: {
      audit_logs: logs.map { |log| serialize_log(log) },
      pagination: {
        limit: pagination_limit,
        offset: pagination_offset,
        has_more: logs.size == pagination_limit
      }
    }
  end

  # GET /audit_logs/:id
  def show
    log = Audits::AuditLog.find(params[:id])
    validate_log_access!(log)

    render json: serialize_log(log)
  end

  private

  def organization
    @_organization ||= Organizations::Organization.find(params[:organization_id])
  end

  def validate_organization_access!
    unless params[:organization_id].present?
      render json: { error: "organization_id is required" }, status: :bad_request
      return
    end

    unless current_user.member_of?(organization)
      raise DomainErrors::AuthorizationError.new(
        user_id: current_user.id,
        action: :view_audit_logs,
        unauthorized_organization_ids: [organization.id]
      )
    end
  end

  def validate_log_access!(log)
    unless current_user.member_of?(log.organization)
      raise DomainErrors::AuthorizationError.new(
        user_id: current_user.id,
        action: :view_audit_log,
        unauthorized_organization_ids: [log.organization_id]
      )
    end
  end

  def apply_filters(logs)
    logs = logs.by_action(params[:action]) if params[:action].present?
    logs = logs.for_actor(params[:actor_id]) if params[:actor_id].present?
    logs = logs.where("created_at >= ?", Time.iso8601(params[:since])) if params[:since].present?
    logs = logs.where("created_at <= ?", Time.iso8601(params[:until])) if params[:until].present?
    logs
  end

  def pagination_limit
    [(params[:limit] || 50).to_i, 100].min
  end

  def pagination_offset
    (params[:offset] || 0).to_i
  end

  def serialize_log(log)
    {
      id: log.id,
      action: log.action,
      actor: {
        id: log.actor_id,
        email: log.actor_email
      },
      auditable: {
        type: log.auditable_type,
        id: log.auditable_id
      },
      organization: {
        id: log.organization_id,
        name: log.organization.name
      },
      metadata: log.metadata,
      created_at: log.created_at.iso8601
    }
  end
end
