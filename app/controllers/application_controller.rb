# frozen_string_literal: true

class ApplicationController < ActionController::API
  include ErrorHandling

  private

  def require_authentication
    return if current_user

    render json: { error: "Authentication required" }, status: :unauthorized
  end

  def current_user
    # In production, this would decode JWT or session token.
    # Simplified for portfolio demonstration.
    @_current_user ||= authenticate_from_header
  end

  def authenticate_from_header
    token = request.headers["Authorization"]&.remove("Bearer ")
    return nil if token.blank?

    # Simple token-based lookup. Production would use JWT.
    Users::User.find_by(id: token)
  end
end
