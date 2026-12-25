# frozen_string_literal: true

module EnrichKit
  # The catalog of provider-neutral business operations.
  #
  # Providers declare which of these they support. Provider-specific
  # functionality lives in provider extensions and is not listed here.
  module Operations
    ALL = %w[
      addresses.suggest
      addresses.normalize
      addresses.geocode
      addresses.reverse_geocode
      addresses.find
      addresses.locate_ip
      companies.find
      companies.suggest
      banks.find
      banks.suggest
      names.suggest
      names.normalize
      phones.normalize
      emails.suggest
      emails.normalize
    ].freeze

    module_function

    def known?(operation)
      ALL.include?(operation.to_s)
    end

    def normalize(operation)
      name = operation.to_s
      raise UnsupportedOperationError.new("Unknown operation #{name.inspect}", operation: name) unless known?(name)

      name
    end
  end
end
