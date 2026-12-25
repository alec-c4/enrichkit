# frozen_string_literal: true

require "enrichkit"
require "enrichkit/rails/version"
require "enrichkit/rails/configuration"
require "enrichkit/rails/railtie"

module EnrichKit
  # Optional Rails integration. Provider-neutral: the application chooses and
  # configures its provider in config/initializers/enrichkit.rb.
  module Rails
    @mutex = Mutex.new
    @client = nil

    class << self
      # The application's default client, built on first use from
      # config.enrichkit. Building it makes no network calls.
      def client
        @client || @mutex.synchronize { @client ||= build_client }
      end

      # Builds a new client from config.enrichkit; pass +provider:+ for
      # another tenant or credential set.
      def build_client(provider: nil, config: configuration)
        EnrichKit::Client.new(
          provider: provider || config.resolve_provider,
          logger: config.log ? ::Rails.logger : nil,
          cache: config.build_cache(::Rails.cache),
          instrumenter: config.instrument ? ActiveSupport::Notifications : nil,
          include_raw: config.include_raw
        )
      end

      def reset_client!
        @mutex.synchronize { @client = nil }
      end

      def configuration
        ::Rails.application.config.enrichkit
      end

      # Reads a secret from ENV first, then from Rails credentials. Never
      # writes credentials. Raises ConfigurationError if a required secret is
      # missing.
      def secret(env:, credentials:, required: true)
        value = ENV[env].to_s.strip
        value = ::Rails.application.credentials.dig(*credentials).to_s.strip if value.empty?
        return value unless value.empty?
        return nil unless required

        raise ConfigurationError, "Set #{env} or credentials #{Array(credentials).join(".")}"
      end
    end
  end
end
