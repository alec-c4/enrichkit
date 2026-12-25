# frozen_string_literal: true

module EnrichKit
  # Builds immutable Data classes whose attributes are all optional.
  #
  # Attributes listed in +hashes+ default to an empty Hash. Every attribute is
  # deep-frozen so results shared between threads cannot be mutated.
  module Value
    module_function

    def define(*attributes, hashes: [], &block)
      defaults = attributes.to_h { |name| [name, hashes.include?(name) ? {} : nil] }.freeze

      Data.define(*attributes) do
        define_method(:initialize) do |**values|
          unknown = values.keys - defaults.keys
          raise ArgumentError, "unknown attributes: #{unknown.join(", ")}" if unknown.any?

          super(**defaults.merge(values).transform_values { |value| Value.deep_freeze(value) })
        end

        class_eval(&block) if block
      end
    end

    def deep_freeze(value)
      case value
      when Hash then value.to_h { |key, item| [deep_freeze(key), deep_freeze(item)] }.freeze
      when Array then value.map { |item| deep_freeze(item) }.freeze
      when String then value.frozen? ? value : value.dup.freeze
      else value.freeze
      end
    end
  end
end
