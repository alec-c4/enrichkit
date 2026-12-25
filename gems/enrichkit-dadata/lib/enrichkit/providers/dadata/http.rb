# frozen_string_literal: true

require "faraday"
require "json"
require "securerandom"

module EnrichKit
  module Providers
    class Dadata
      # Faraday-based transport. Knows DaData's hosts, endpoint authentication
      # and HTTP error semantics; nothing outside this adapter does.
      #
      # It never retries: most DaData endpoints are billed per request, and a
      # timeout may happen after the request was processed and charged.
      class Http
        Family = Data.define(:url, :access_denied)

        # Fixed, trusted HTTPS base URLs. 403 meanings follow each family's
        # documentation, so a 403 is never reported as bad credentials.
        FAMILIES = {
          suggestions: Family.new(
            url: "https://suggestions.dadata.ru/suggestions/api/4_1/rs/",
            access_denied: "unknown API key, unconfirmed email or exhausted daily limit"
          ),
          cleaner: Family.new(
            url: "https://cleaner.dadata.ru/api/v1/",
            access_denied: "unconfirmed email or insufficient balance"
          ),
          profile: Family.new(url: "https://dadata.ru/api/v2/", access_denied: "access to the profile API was refused"),
          api: Family.new(url: "https://api.dadata.ru/", access_denied: "unconfirmed email or insufficient balance"),
          documents: Family.new(
            url: "https://docs.dadata.ru/api/v1/",
            access_denied: "unknown keys or insufficient limits or balance"
          )
        }.freeze

        # +path+ may contain %{name}, filled with a validated dictionary or type name.
        Endpoint = Data.define(:family, :verb, :path, :secret)

        ENDPOINTS = {
          suggest: Endpoint.new(family: :suggestions, verb: :post, path: "suggest/%{name}", secret: false),
          find_by_id: Endpoint.new(family: :suggestions, verb: :post, path: "findById/%{name}", secret: false),
          geolocate: Endpoint.new(family: :suggestions, verb: :post, path: "geolocate/%{name}", secret: false),
          iplocate: Endpoint.new(family: :suggestions, verb: :post, path: "iplocate/address", secret: false),
          find_affiliated: Endpoint.new(family: :suggestions, verb: :post, path: "findAffiliated/party", secret: false),
          find_by_email: Endpoint.new(family: :suggestions, verb: :post, path: "findByEmail/company", secret: true),
          clean: Endpoint.new(family: :cleaner, verb: :post, path: "clean/%{name}", secret: true),
          clean_record: Endpoint.new(family: :cleaner, verb: :post, path: "clean", secret: true),
          balance: Endpoint.new(family: :profile, verb: :get, path: "profile/balance", secret: true),
          daily_stats: Endpoint.new(family: :profile, verb: :get, path: "stat/daily", secret: true),
          versions: Endpoint.new(family: :profile, verb: :get, path: "version", secret: false),
          find_brand: Endpoint.new(family: :api, verb: :post, path: "findById/brand", secret: true),
          extract: Endpoint.new(family: :documents, verb: :multipart, path: "extract", secret: true),
          extract_document: Endpoint.new(family: :documents, verb: :multipart, path: "extract/%{name}", secret: true)
        }.freeze

        NAME_PATTERN = /\A[a-z][a-z0-9_]*\z/
        KEY_PATTERN = /\A[[:graph:]]+\z/

        attr_reader :connections

        def initialize(api_key:, secret_key:, timeout:, open_timeout:, document_timeout:, adapter:)
          @api_key = credential("api_key", api_key, required: true)
          @secret_key = credential("secret_key", secret_key, required: false)
          @connections = FAMILIES.to_h do |family, config|
            read_timeout = (family == :documents) ? document_timeout : timeout
            [family, build_connection(config.url, read_timeout, open_timeout, adapter)]
          end.freeze
          freeze
        end

        # Performs one request and returns the parsed, deep-frozen JSON body.
        # +context+ is the operation name reported in errors.
        def request(endpoint_name, name: nil, body: nil, context: nil)
          endpoint = ENDPOINTS.fetch(endpoint_name)
          path = expand(endpoint.path, name)
          context ||= path
          headers = auth_headers(endpoint, path)
          response = perform(endpoint, path, headers, body, context)
          handle(response, FAMILIES.fetch(endpoint.family), context)
        end

        def self.valid_name?(name)
          NAME_PATTERN.match?(name.to_s)
        end

        def inspect
          "#<#{self.class.name}>"
        end
        alias_method :to_s, :inspect

        private

        def credential(label, value, required:)
          return nil if value.nil? && !required
          raise ConfigurationError, "DaData #{label} is required" if value.nil? || value.to_s.strip.empty?
          raise ConfigurationError, "DaData #{label} contains invalid characters" unless KEY_PATTERN.match?(value.to_s)

          value.to_s.dup.freeze
        end

        def build_connection(url, read_timeout, open_timeout, adapter)
          Faraday.new(
            url:,
            request: {timeout: read_timeout, open_timeout:},
            ssl: {verify: true},
            headers: {"Accept" => "application/json", "User-Agent" => "enrichkit-dadata/#{Dadata::VERSION}"}
          ) do |builder|
            builder.adapter(*Array(adapter))
          end
        end

        def expand(template, name)
          return template unless template.include?("%{name}")
          raise ValidationError, "DaData dictionary name must match #{NAME_PATTERN.inspect}" unless self.class.valid_name?(name)

          format(template, name:)
        end

        def auth_headers(endpoint, path)
          headers = {"Authorization" => "Token #{@api_key}"}
          return headers unless endpoint.secret
          raise ConfigurationError, "DaData secret_key is required for #{path}" unless @secret_key

          headers.merge("X-Secret" => @secret_key)
        end

        def perform(endpoint, path, headers, body, context)
          connection = connections.fetch(endpoint.family)
          case endpoint.verb
          when :get
            connection.get(path, nil, headers)
          when :post
            connection.post(path, JSON.generate(body), headers.merge("Content-Type" => "application/json"))
          when :multipart
            boundary = "enrichkit-#{SecureRandom.hex(16)}"
            connection.post(path, Multipart.encode(body, boundary),
              headers.merge("Content-Type" => "multipart/form-data; boundary=#{boundary}"))
          end
        rescue Faraday::Error => e
          raise transport_error(e, context), cause: nil
        end

        # Faraday reports connect timeouts as ConnectionFailed wrapping Net::OpenTimeout.
        def transport_error(error, context)
          timed_out = error.is_a?(Faraday::TimeoutError) ||
            (error.respond_to?(:wrapped_exception) && error.wrapped_exception.is_a?(::Timeout::Error))
          return EnrichKit::TimeoutError.new("DaData request timed out", provider: :dadata, operation: context) if timed_out

          TransportError.new("DaData connection failed", provider: :dadata, operation: context)
        end

        def handle(response, family, context)
          status = response.status
          return parse(response.body, status, context) if (200..299).cover?(status)

          raise error_for(status, family, response.headers, context)
        end

        def error_for(status, family, headers, context)
          info = {provider: :dadata, operation: context, status:}
          case status
          when 400, 413 then ValidationError.new("DaData rejected the request (HTTP #{status})", **info)
          when 401 then AuthenticationError.new("DaData did not accept the credentials (HTTP 401)", **info)
          when 403 then AccessDeniedError.new("DaData denied access (HTTP 403): #{family.access_denied}", **info)
          when 429 then RateLimitError.new("DaData rate limit exceeded (HTTP 429)", retry_after: retry_after(headers), **info)
          when 300..399 then InvalidResponseError.new("DaData responded with unexpected HTTP #{status}", **info)
          when 500..599 then ProviderError.new("DaData service error (HTTP #{status})", **info)
          else ProviderError.new("DaData rejected the request (HTTP #{status})", **info)
          end
        end

        def retry_after(headers)
          value = headers["Retry-After"].to_s
          value.match?(/\A\d+\z/) ? value.to_i : nil
        end

        def parse(body, status, context)
          Value.deep_freeze(JSON.parse(body.to_s))
        rescue JSON::ParserError
          raise InvalidResponseError.new("DaData returned malformed JSON", provider: :dadata, operation: context,
            status:), cause: nil
        end
      end

      # Minimal multipart/form-data encoder, to avoid an extra dependency.
      module Multipart
        module_function

        # +parts+: Array of {name:, body:, filename: nil, content_type: nil}.
        def encode(parts, boundary)
          body = parts.map do |part|
            disposition = "Content-Disposition: form-data; name=\"#{part[:name]}\""
            disposition << "; filename=\"#{part[:filename]}\"" if part[:filename]
            head = "--#{boundary}\r\n#{disposition}\r\n"
            head << "Content-Type: #{part[:content_type]}\r\n" if part[:content_type]
            head.b + "\r\n".b + part[:body].b + "\r\n".b
          end
          body.join.b + "--#{boundary}--\r\n".b
        end
      end
    end
  end
end
