# frozen_string_literal: true

require_relative "boot"

require "rails"
require "action_controller/railtie"
require "action_view/railtie"

Bundler.require(*Rails.groups)

# DADATA_API_KEY and DADATA_SECRET_KEY come from the environment or from
# examples/.env (copy examples/.env.example). Tests never read that file.
unless Rails.env.test?
  require "dotenv"
  Dotenv.load(File.expand_path("../../.env", __dir__))
end

module EnrichKitExample
  class Application < Rails::Application
    config.load_defaults 8.1
    config.eager_load = Rails.env.production?
    config.logger = ActiveSupport::Logger.new($stdout) unless Rails.env.test?
    config.autoload_paths << root.join("app/services")
  end
end
