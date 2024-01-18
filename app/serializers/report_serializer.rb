# frozen_string_literal: true

# Formats reports for API responses.
#
# Kept intentionally simple. For complex needs, consider Alba or Blueprinter.
# Avoiding full serializer libraries keeps dependencies minimal.
#
class ReportSerializer
  class << self
    def one(report)
      {
        id: report.id,
        title: report.title,
        status: report.status,
        content: report.content&.body&.to_html,
        content_plain: report.content&.body&.to_plain_text,
        organizations: report.organizations.map { |org| organization_data(org) },
        created_at: report.created_at.iso8601,
        updated_at: report.updated_at.iso8601
      }
    end

    def collection(reports)
      {
        reports: reports.map { |report| summary(report) },
        count: reports.size
      }
    end

    private

    def summary(report)
      {
        id: report.id,
        title: report.title,
        status: report.status,
        organizations: report.organizations.map { |org| organization_data(org) },
        created_at: report.created_at.iso8601
      }
    end

    def organization_data(org)
      {
        id: org.id,
        name: org.name,
        slug: org.slug
      }
    end
  end
end
