# frozen_string_literal: true

module Reports
  class ReportOwnership < ApplicationRecord
    belongs_to :report, class_name: "Reports::Report"
    belongs_to :organization, class_name: "Organizations::Organization"

    validates :report_id, uniqueness: { scope: :organization_id }

    scope :for_report, ->(report) { where(report: report) }
    scope :for_organization, ->(org) { where(organization: org) }
  end
end
