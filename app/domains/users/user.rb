# frozen_string_literal: true

module Users
  class User < ApplicationRecord
    has_secure_password

    has_many :memberships,
             class_name: "Organizations::Membership",
             dependent: :destroy

    has_many :organizations,
             through: :memberships,
             class_name: "Organizations::Organization"

    has_many :audit_logs,
             class_name: "Audits::AuditLog",
             foreign_key: :actor_id,
             dependent: :restrict_with_error,
             inverse_of: :actor

    validates :email,
              presence: true,
              uniqueness: { case_sensitive: false },
              format: { with: URI::MailTo::EMAIL_REGEXP }

    validates :name, presence: true

    normalizes :email, with: ->(email) { email.strip.downcase }

    # Check if user has membership in the given organization.
    def member_of?(organization)
      organization_ids.include?(organization.id)
    end

    # Check if user has membership in ALL given organizations.
    # Returns array of organization IDs where membership is missing.
    def unauthorized_organization_ids(organizations)
      target_ids = organizations.map(&:id).to_set
      member_ids = organization_ids.to_set

      (target_ids - member_ids).to_a
    end
  end
end
