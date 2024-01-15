# frozen_string_literal: true

module Organizations
  class Organization < ApplicationRecord
    has_many :memberships,
             class_name: "Organizations::Membership",
             dependent: :destroy

    has_many :users,
             through: :memberships,
             class_name: "Users::User"

    has_many :report_ownerships,
             class_name: "Reports::ReportOwnership",
             dependent: :restrict_with_error

    has_many :reports,
             through: :report_ownerships,
             class_name: "Reports::Report"

    has_many :audit_logs,
             class_name: "Audits::AuditLog",
             dependent: :restrict_with_error

    validates :name, presence: true
    validates :slug,
              presence: true,
              uniqueness: true,
              format: {
                with: /\A[a-z0-9\-]+\z/,
                message: "must contain only lowercase letters, numbers, and hyphens"
              }

    normalizes :slug, with: ->(slug) { slug.strip.downcase }
  end
end
