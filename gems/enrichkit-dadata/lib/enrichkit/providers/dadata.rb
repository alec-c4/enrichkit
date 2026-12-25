# frozen_string_literal: true

require "enrichkit"
require "enrichkit/dadata/version"
require "enrichkit/providers/dadata/http"
require "enrichkit/providers/dadata/mapper"
require "enrichkit/providers/dadata/business_operations"
require "enrichkit/providers/dadata/extensions"

module EnrichKit
  module Providers
    # Unofficial adapter for the DaData.ru API.
    #
    #   provider = EnrichKit::Providers::Dadata.new(
    #     api_key: ENV.fetch("DADATA_API_KEY"),
    #     secret_key: ENV["DADATA_SECRET_KEY"] # cleaner, profile, brand and document endpoints
    #   )
    #   EnrichKit::Client.new(provider:)
    #
    # Instances are immutable and thread-safe; create one per credential set.
    class Dadata
      include EnrichKit::Provider
      include BusinessOperations
      include Extensions

      VERSION = EnrichKit::Dadata::VERSION
      ID = :dadata
      QUERY_LIMIT = 300

      # Coverage follows DaData's documentation: cleaning, geolocation and IP
      # location are Russia-only; company registries exist for RU, BY and KZ;
      # address suggestions also cover foreign cities with a reduced field set.
      CAPABILITIES = Capabilities.new(
        "addresses.suggest" => :unknown,
        "addresses.normalize" => %w[RU],
        "addresses.geocode" => %w[RU],
        "addresses.reverse_geocode" => %w[RU],
        "addresses.find" => %w[RU],
        "addresses.locate_ip" => %w[RU],
        "companies.find" => %w[RU BY KZ],
        "companies.suggest" => %w[RU BY KZ],
        "banks.find" => %w[RU],
        "banks.suggest" => %w[RU],
        "names.suggest" => %w[RU],
        "names.normalize" => %w[RU],
        "phones.normalize" => :any,
        "emails.suggest" => :any,
        "emails.normalize" => :any
      )

      # * +api_key+ - required for every endpoint.
      # * +secret_key+ - required for cleaner, profile balance/stats,
      #   company-by-email, brand and document endpoints.
      # * +timeout+ / +open_timeout+ - seconds, JSON endpoints.
      # * +document_timeout+ - seconds, document recognition uploads.
      # * +adapter+ - Faraday adapter name and arguments, e.g. +:net_http+.
      def initialize(api_key:, secret_key: nil, timeout: 10, open_timeout: 5, document_timeout: 600,
        adapter: Faraday.default_adapter)
        {timeout:, open_timeout:, document_timeout:}.each do |name, value|
          raise ConfigurationError, "DaData #{name} must be a positive number" unless value.is_a?(Numeric) && value.positive?
        end

        @http = Http.new(api_key:, secret_key:, timeout:, open_timeout:, document_timeout:, adapter:)
        freeze
      end

      def id = ID

      def capabilities = CAPABILITIES

      def call(request)
        ensure_supported!(request)
        perform(request)
      end

      def inspect
        "#<#{self.class.name} id=#{id}>"
      end
      alias_method :to_s, :inspect

      private

      attr_reader :http

      def query(value, name: "query")
        text = Validate.text(name, value)
        raise ValidationError, "#{name} must be at most #{QUERY_LIMIT} characters for DaData" if text.length > QUERY_LIMIT

        text
      end
    end
  end
end
