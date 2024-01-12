# frozen_string_literal: true

Rails.application.routes.draw do
  # Reports CRUD
  resources :reports, only: [:index, :show, :create, :update, :destroy]

  # Audit logs - read only, no create/update/destroy
  resources :audit_logs, only: [:index, :show]

  # Health check for deployment verification
  get "health", to: ->(_env) { [200, {}, ["ok"]] }
end
