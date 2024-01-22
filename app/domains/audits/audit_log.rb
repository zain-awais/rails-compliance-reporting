# frozen_string_literal: true

module Audits
  class AuditLog < ApplicationRecord
    ACTIONS = %w[
      report.created
      report.updated
      report.deleted
      report.status_changed
      report.ownership_added
      report.ownership_removed
    ].freeze

    belongs_to :actor, class_name: "Users::User"
    belongs_to :organization, class_name: "Organizations::Organization"
    belongs_to :auditable, polymorphic: true

    validates :action, presence: true, inclusion: { in: ACTIONS }
    validates :actor_email, presence: true
    validates :auditable_type, presence: true
    validates :auditable_id, presence: true

    # Immutability: prevent any modifications after creation
    after_find :readonly!

    # Explicitly prevent update and destroy at the model level
    def update(*)
      raise DomainErrors::ImmutabilityViolationError.new(
        record_class: self.class,
        record_id: id
      )
    end

    def update!(*)
      raise DomainErrors::ImmutabilityViolationError.new(
        record_class: self.class,
        record_id: id
      )
    end

    def destroy
      raise DomainErrors::ImmutabilityViolationError.new(
        record_class: self.class,
        record_id: id
      )
    end

    def destroy!
      raise DomainErrors::ImmutabilityViolationError.new(
        record_class: self.class,
        record_id: id
      )
    end

    scope :for_organization, ->(org) { where(organization: org) }
    scope :for_actor, ->(user) { where(actor: user) }
    scope :for_auditable, ->(record) {
      where(auditable_type: record.class.name, auditable_id: record.id)
    }
    scope :by_action, ->(action) { where(action: action) }
    scope :recent, -> { order(created_at: :desc) }

    # No updated_at column exists, but ensure Rails doesn't try to set it
    self.record_timestamps = false

    before_create :set_created_at

    private

    def set_created_at
      self.created_at ||= Time.current
    end
  end
end
