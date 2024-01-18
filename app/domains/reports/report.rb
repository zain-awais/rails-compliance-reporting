# frozen_string_literal: true

module Reports
  class Report < ApplicationRecord
    STATUSES = %w[draft submitted approved rejected archived].freeze

    has_rich_text :content

    has_many :report_ownerships,
             class_name: "Reports::ReportOwnership",
             dependent: :destroy

    has_many :organizations,
             through: :report_ownerships,
             class_name: "Organizations::Organization"

    has_many :audit_logs,
             class_name: "Audits::AuditLog",
             as: :auditable,
             dependent: :restrict_with_error

    validates :title, presence: true, length: { maximum: 500 }
    validates :status, presence: true, inclusion: { in: STATUSES }

    scope :drafts, -> { where(status: "draft") }
    scope :submitted, -> { where(status: "submitted") }
    scope :approved, -> { where(status: "approved") }

    # Full-text search across report content via ActionText.
    # Uses PostgreSQL tsvector generated column on action_text_rich_texts.
    scope :search, ->(query) {
      return none if query.blank?

      joins(:content_rich_text)
        .where(
          "action_text_rich_texts.searchable_content @@ plainto_tsquery('english', ?)",
          query
        )
    }

    # Reports accessible to a given user through their organization memberships.
    scope :accessible_by, ->(user) {
      joins(:report_ownerships)
        .where(report_ownerships: { organization_id: user.organization_ids })
        .distinct
    }

    # Reports owned by specific organization(s).
    scope :for_organization, ->(organization) {
      joins(:report_ownerships)
        .where(report_ownerships: { organization: organization })
    }

    def draft?
      status == "draft"
    end

    def editable?
      draft?
    end
  end
end
