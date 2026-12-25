# frozen_string_literal: true

module EnrichKit
  # What a provider can do for one operation.
  #
  # +countries+ is one of:
  # * an Array of ISO 3166-1 alpha-2 codes the provider documents coverage for;
  # * +:any+ when the operation is not tied to a jurisdiction (e.g. email syntax);
  # * +:unknown+ when the provider does not document its coverage.
  Capability = Data.define(:operation, :countries) do
    # true, false, or nil when coverage is unknown.
    def coverage(country)
      case countries
      when :any then true
      when :unknown then nil
      else countries.include?(country)
      end
    end
  end

  # An immutable set of Capability records, keyed by operation name.
  class Capabilities
    COVERAGE_KEYWORDS = %i[any unknown].freeze

    def initialize(declarations)
      @by_operation = declarations.to_h do |operation, countries|
        name = operation.to_s
        raise ConfigurationError, "Capabilities declare an unknown operation #{name.inspect}" unless Operations.known?(name)

        [name, Capability.new(operation: name, countries: normalize_countries(name, countries))]
      end.freeze
      freeze
    end

    def operations
      @by_operation.keys
    end

    def fetch(operation)
      @by_operation[operation.to_s]
    end

    # An operation is supported for a country unless the provider's coverage
    # explicitly excludes it. Unknown coverage does not block an explicit call.
    def supports?(operation, country: nil)
      capability = fetch(operation)
      return false unless capability
      return true if country.nil?

      capability.coverage(Country.normalize(country)) != false
    end

    def coverage(operation, country)
      capability = fetch(operation)
      return false unless capability

      capability.coverage(Country.normalize(country))
    end

    def each(&)
      @by_operation.each_value(&)
    end

    private

    def normalize_countries(operation, countries)
      return countries if COVERAGE_KEYWORDS.include?(countries)

      list = Array(countries)
      raise ConfigurationError, "#{operation} must list at least one country, :any or :unknown" if list.empty?

      list.map { |code| Country.normalize(code, error_class: ConfigurationError) }.uniq.freeze
    end
  end
end
