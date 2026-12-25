# frozen_string_literal: true

module EnrichKit
  # The provider contract. A provider is any object that responds to:
  #
  # * +id+ - a stable Symbol identifier, e.g. +:dadata+;
  # * +capabilities+ - an EnrichKit::Capabilities;
  # * +supports?(operation, country: nil)+ - whether it can run the operation;
  # * +call(request)+ - runs an EnrichKit::Request and returns an
  #   EnrichKit::Result, or raises an EnrichKit::Error subclass.
  #
  # Including this module provides +supports?+ and +ensure_supported!+ on top
  # of +id+ and +capabilities+. Inheritance is not required.
  module Provider
    REQUIRED_METHODS = %i[id capabilities call].freeze

    def self.implemented_by?(object)
      REQUIRED_METHODS.all? { |name| object.respond_to?(name) }
    end

    def self.unsupported(provider, request)
      declared = provider.capabilities.fetch(request.operation)
      suffix = (declared && request.country) ? " for #{request.country}" : ""
      UnsupportedOperationError.new("#{provider.id} does not support #{request.operation}#{suffix}",
        provider: provider.id, operation: request.operation)
    end

    def supports?(operation, country: nil)
      capabilities.supports?(operation, country:)
    end

    private

    def ensure_supported!(request)
      raise Provider.unsupported(self, request) unless supports?(request.operation, country: request.country)
    end
  end
end
