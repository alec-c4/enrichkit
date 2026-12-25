# frozen_string_literal: true

Rails.application.configure do
  config.enable_reloading = true
  config.consider_all_requests_local = true
  config.cache_store = :memory_store
end
