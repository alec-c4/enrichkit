# frozen_string_literal: true

module EnrichKit
  # Where a result came from. +raw+ is the provider's parsed response and is
  # only kept when the caller asked for it (+include_raw: true+).
  Metadata = Data.define(:provider, :operation, :country, :raw) do
    def initialize(provider:, operation:, country: nil, raw: nil)
      super(provider:, operation:, country:, raw: Value.deep_freeze(raw))
    end

    def inspect
      "#<data #{self.class.name} provider=#{provider.inspect} operation=#{operation.inspect} " \
        "country=#{country.inspect} raw=#{raw.nil? ? "nil" : "[FILTERED]"}>"
    end
    alias_method :to_s, :inspect
  end

  # The outcome of a successful operation.
  #
  # +value+ is a single value object (or nil) for normalize/geocode/locate_ip
  # operations, and an Array for suggest/find/reverse_geocode. An empty Array or
  # nil is a successful "nothing found", not an error.
  Result = Data.define(:value, :metadata) do
    def initialize(value:, metadata:)
      super(value: value.is_a?(Array) ? value.dup.freeze : value, metadata:)
    end

    def values
      case value
      when nil then []
      when Array then value
      else [value]
      end
    end

    def empty?
      values.empty?
    end

    def provider = metadata.provider

    def operation = metadata.operation
  end

  # A validated call to one provider operation. +params+ use the provider-neutral
  # names of the operation; +options+ are passed to the provider verbatim.
  Request = Data.define(:operation, :params, :country, :options, :include_raw) do
    def initialize(operation:, params: {}, country: nil, options: {}, include_raw: false)
      super(
        operation: operation.to_s.freeze,
        params: Value.deep_freeze(params),
        country:,
        options: Value.deep_freeze(options),
        include_raw:
      )
    end

    def inspect
      "#<data #{self.class.name} operation=#{operation.inspect} country=#{country.inspect} " \
        "params=[FILTERED] options=[FILTERED]>"
    end
    alias_method :to_s, :inspect
  end
end
