# frozen_string_literal: true

module Organizations
  class Membership < ApplicationRecord
    ROLES = %w[member admin owner].freeze

    belongs_to :user, class_name: "Users::User"
    belongs_to :organization, class_name: "Organizations::Organization"

    validates :role, presence: true, inclusion: { in: ROLES }
    validates :user_id, uniqueness: { scope: :organization_id }

    scope :for_user, ->(user) { where(user: user) }
    scope :for_organization, ->(org) { where(organization: org) }
    scope :admins, -> { where(role: %w[admin owner]) }
  end
end
