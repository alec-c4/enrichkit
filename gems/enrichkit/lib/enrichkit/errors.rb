# frozen_string_literal: true

module EnrichKit
  # Base class for every error raised by EnrichKit and its providers.
  #
  # Messages and attributes are built by EnrichKit itself from safe values
  # (provider id, operation name, HTTP status, provider error code). They never
  # contain credentials, request bodies or response payloads, so errors can be
  # logged and reported as-is.
  class Error < StandardError
    attr_reader :provider, :operation, :status, :code

    def initialize(message = nil, provider: nil, operation: nil, status: nil, code: nil)
      super(message)
      @provider = provider
      @operation = operation
      @status = status
      @code = code
    end

    # Whether retrying the same request later may succeed. EnrichKit never
    # retries on its own; this only informs the caller's retry policy.
    def temporary?
      false
    end

    def inspect
      context = {provider:, operation:, status:, code:}.compact.map { |key, value| "#{key}=#{value}" }
      details = context.empty? ? "" : " (#{context.join(" ")})"
      "#<#{self.class.name}: #{message}#{details}>"
    end
  end

  # The library or a provider was configured incorrectly, e.g. a missing key.
  class ConfigurationError < Error; end

  # The input was rejected, either locally before any request or by the provider.
  class ValidationError < Error; end

  # The configured provider does not offer the operation, or not for the requested country.
  class UnsupportedOperationError < Error; end

  # The provider answered with an error or with something EnrichKit cannot use.
  class ProviderError < Error
    def temporary?
      !status.nil? && status >= 500
    end
  end

  # Credentials are missing or were not recognized (typically HTTP 401).
  class AuthenticationError < ProviderError; end

  # The provider refused the request: unconfirmed account, exhausted balance or
  # daily limit, disabled feature or, for some endpoints, an unknown key.
  class AccessDeniedError < ProviderError; end

  # Too many requests. +retry_after+ holds seconds when the provider sent them.
  class RateLimitError < ProviderError
    attr_reader :retry_after

    def initialize(message = nil, retry_after: nil, **context)
      super(message, **context)
      @retry_after = retry_after
    end

    def temporary?
      true
    end
  end

  # The provider answered with a body that does not match its documented format.
  class InvalidResponseError < ProviderError
    def temporary?
      false
    end
  end

  # The request did not complete: connection, TLS or protocol failure.
  # A billable request may still have been processed and charged.
  class TransportError < Error
    def temporary?
      true
    end
  end

  # The request timed out. The provider may still have processed (and billed) it.
  class TimeoutError < TransportError; end
end
