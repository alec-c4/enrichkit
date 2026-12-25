# frozen_string_literal: true

module EnrichKit
  # Entry point for business operations against one explicitly configured provider.
  #
  #   client = EnrichKit::Client.new(provider: EnrichKit::Providers::Dadata.new(api_key: "..."))
  #   client.addresses.suggest("Москва, Тверская")
  #
  # Clients are immutable and hold no global state: build one per tenant or
  # credential set and share it between threads.
  class Client
    EVENT = "request.enrichkit"
    RESOURCES = {
      addresses: Resources::Addresses, companies: Resources::Companies, banks: Resources::Banks,
      names: Resources::Names, phones: Resources::Phones, emails: Resources::Emails
    }.freeze

    attr_reader :provider

    # * +logger+ - receives one line per call with provider, operation, outcome
    #   and duration; never inputs or outputs.
    # * +cache+ - an EnrichKit::Cache; nothing is cached without one.
    # * +instrumenter+ - responds to +instrument(name, payload) { }+, e.g.
    #   ActiveSupport::Notifications. Payloads carry metadata only.
    # * +include_raw+ - keep the provider's parsed response in Result#metadata.
    def initialize(provider:, logger: nil, cache: nil, instrumenter: nil, include_raw: false)
      raise ConfigurationError, "Client requires a provider" if provider.nil?
      unless Provider.implemented_by?(provider)
        raise ConfigurationError, "Provider must respond to #{Provider::REQUIRED_METHODS.join(", ")}"
      end

      @provider = provider
      @logger = logger
      @cache = cache
      @instrumenter = instrumenter
      @include_raw = include_raw ? true : false
      @resources = RESOURCES.transform_values { |klass| klass.new(self) }.freeze
      freeze
    end

    def addresses = @resources[:addresses]

    def companies = @resources[:companies]

    def banks = @resources[:banks]

    def names = @resources[:names]

    def phones = @resources[:phones]

    def emails = @resources[:emails]

    def supports?(operation, country: nil)
      provider.supports?(operation.to_s, country: Country.normalize(country))
    end

    # Low-level entry used by the resource groups; params use the
    # provider-neutral names documented for each operation.
    def call(operation, params, country: nil, options: {})
      request = build_request(operation, params, country, options)
      ensure_supported!(request)

      payload = {provider: provider.id, operation: request.operation, country: request.country, cached: false}
      instrument(payload) { measure(request) { execute(request, payload) } }
    end

    def inspect
      "#<#{self.class.name} provider=#{provider.id}>"
    end

    private

    def build_request(operation, params, country, options)
      Request.new(
        operation: Operations.normalize(operation),
        params:,
        country: Country.normalize(country),
        options: Validate.options(options),
        include_raw: @include_raw
      )
    end

    def ensure_supported!(request)
      return if provider.supports?(request.operation, country: request.country)

      raise Provider.unsupported(provider, request)
    end

    def execute(request, payload)
      result =
        if @cache&.cacheable?(request)
          value, hit = @cache.lookup(provider.id, request) { invoke(request) }
          payload[:cached] = hit
          value
        else
          invoke(request)
        end
      payload[:result_count] = result.values.size
      result
    end

    def invoke(request)
      result = provider.call(request)
      return result if result.is_a?(Result)

      raise InvalidResponseError.new("#{provider.id} returned #{result.class} instead of EnrichKit::Result",
        provider: provider.id, operation: request.operation)
    end

    def instrument(payload, &)
      return yield(payload) unless @instrumenter

      @instrumenter.instrument(EVENT, payload, &)
    end

    def measure(request)
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      result = yield
      log(request, started, "outcome=ok")
      result
    rescue => e
      log(request, started, "outcome=error error=#{e.class.name}")
      raise
    end

    def log(request, started, outcome)
      return unless @logger

      duration = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round(1)
      level = outcome.start_with?("outcome=ok") ? :info : :warn
      @logger.public_send(level) do
        "enrichkit provider=#{provider.id} operation=#{request.operation} #{outcome} duration_ms=#{duration}"
      end
    end
  end
end
