# frozen_string_literal: true

# Orchestrates report operations. Business logic lives in domain layer.
#
# Controller responsibilities:
# - HTTP parameter handling
# - Calling domain operations
# - HTTP response formatting
# - Error translation to HTTP status codes
#
# Controller does NOT:
# - Contain business logic
# - Perform authorization directly
# - Manipulate models directly (except reads)
#
class ReportsController < ApplicationController
  before_action :require_authentication

  # GET /reports
  # Lists reports accessible to the current user.
  # Supports full-text search via ?q= parameter.
  def index
    reports = Reports::Report
      .accessible_by(current_user)
      .includes(:organizations)
      .order(created_at: :desc)

    reports = reports.search(params[:q]) if params[:q].present?

    render json: ReportSerializer.collection(reports)
  end

  # GET /reports/:id
  def show
    report = find_accessible_report

    render json: ReportSerializer.one(report)
  end

  # POST /reports
  def create
    result = Reports::CreateReport.call(
      actor: current_user,
      title: report_params[:title],
      content: report_params[:content],
      organization_ids: report_params[:organization_ids]
    )

    render json: ReportSerializer.one(result.report), status: :created
  end

  # PATCH/PUT /reports/:id
  def update
    result = Reports::UpdateReport.call(
      actor: current_user,
      report_id: params[:id],
      **update_params
    )

    render json: ReportSerializer.one(result.report)
  end

  # DELETE /reports/:id
  def destroy
    result = Reports::DeleteReport.call(
      actor: current_user,
      report_id: params[:id]
    )

    render json: { deleted: true, report_id: result.deleted_report_id }
  end

  private

  def find_accessible_report
    report = Reports::Report.find_by(id: params[:id])

    raise DomainErrors::ReportNotFoundError.new(report_id: params[:id]) unless report

    policy = Reports::ReportPolicy.new(current_user, report: report)
    policy.authorize!(:read)

    report
  end

  def report_params
    params.require(:report).permit(:title, :content, organization_ids: [])
  end

  def update_params
    permitted = params.require(:report).permit(:title, :content, :status, organization_ids: [])

    # Convert to kwargs hash, excluding keys not present in params
    {}.tap do |h|
      h[:title] = permitted[:title] if permitted.key?(:title)
      h[:content] = permitted[:content] if permitted.key?(:content)
      h[:status] = permitted[:status] if permitted.key?(:status)
      h[:organization_ids] = permitted[:organization_ids] if permitted.key?(:organization_ids)
    end
  end
end
