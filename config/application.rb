# frozen_string_literal: true

require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_text/engine"
require "active_storage/engine"

Bundler.require(*Rails.groups)

module RailsComplianceReporting
  class Application < Rails::Application
    config.load_defaults 7.1

    # API-only mode
    config.api_only = true

    # But we need ActionText for rich text
    config.middleware.use ActionDispatch::Flash

    # Autoload domain directories
    config.autoload_paths += Dir[Rails.root.join("app/domains/*")]
    config.autoload_paths << Rails.root.join("app/errors")
    config.autoload_paths << Rails.root.join("app/serializers")

    # Eager load domain directories in production
    config.eager_load_paths += Dir[Rails.root.join("app/domains/*")]
    config.eager_load_paths << Rails.root.join("app/errors")
    config.eager_load_paths << Rails.root.join("app/serializers")

    # Use PostgreSQL for ActiveRecord
    config.active_record.schema_format = :sql

    # Raise on unpermitted parameters in development/test
    config.action_controller.action_on_unpermitted_parameters = :raise

    # Disable automatic ActiveRecord association lookup
    # Forces explicit relationship definitions
    config.active_record.belongs_to_required_by_default = true
  end
end
