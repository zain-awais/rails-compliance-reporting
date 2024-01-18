# frozen_string_literal: true

module Reports
  # Determines authorization for report operations.
  #
  # Key design decision: Authorization requires explicit organization context.
  # A user might have access to some organizations but not all targeted by an operation.
  # Partial authorization is treated as full denial for compliance.
  #
  # Usage:
  #   policy = ReportPolicy.new(user, organizations: target_orgs)
  #   policy.authorize!(:create)  # Raises if unauthorized
  #   policy.can?(:create)        # Returns boolean
  #
  class ReportPolicy
    attr_reader :user, :report, :organizations

    def initialize(user, report: nil, organizations: [])
      @user = user
      @report = report
      @organizations = Array(organizations)
    end

    # Check if user can perform action. Returns boolean.
    def can?(action)
      case action.to_sym
      when :create then can_create?
      when :read then can_read?
      when :update then can_update?
      when :delete then can_delete?
      else false
      end
    end

    # Authorize action or raise AuthorizationError with details.
    def authorize!(action)
      return if can?(action)

      unauthorized_ids = user.unauthorized_organization_ids(organizations)

      raise DomainErrors::AuthorizationError.new(
        user_id: user.id,
        action: action,
        unauthorized_organization_ids: unauthorized_ids
      )
    end

    private

    def can_create?
      return false if organizations.empty?
      return false unless user_authorized_for_all_organizations?

      true
    end

    def can_read?
      return false if report.nil?

      # User can read if they have access to at least one owning organization
      (user.organization_ids & report.organization_ids).any?
    end

    def can_update?
      return false if report.nil?
      return false unless report.editable?
      return false if organizations.empty?
      return false unless user_authorized_for_all_organizations?

      # Must have access to all current organizations AND all new organizations
      current_org_ids = report.organization_ids
      new_org_ids = organizations.map(&:id)
      all_org_ids = (current_org_ids + new_org_ids).uniq

      user.organization_ids.to_set.superset?(all_org_ids.to_set)
    end

    def can_delete?
      return false if report.nil?
      return false unless report.editable?

      # Must have access to ALL organizations that own the report
      (user.organization_ids.to_set.superset?(report.organization_ids.to_set))
    end

    def user_authorized_for_all_organizations?
      user.unauthorized_organization_ids(organizations).empty?
    end
  end
end
