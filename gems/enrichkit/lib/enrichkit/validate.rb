# frozen_string_literal: true

require "ipaddr"

module EnrichKit
  # Provider-neutral input checks. Messages name the parameter, never its value.
  module Validate
    module_function

    def text(name, value)
      raise ValidationError, "#{name} must be a String" unless value.is_a?(String)

      stripped = value.strip
      raise ValidationError, "#{name} must not be blank" if stripped.empty?

      stripped
    end

    def limit(value)
      return nil if value.nil?
      return value if value.is_a?(Integer) && value.positive?

      raise ValidationError, "limit must be a positive Integer"
    end

    def coordinate(name, value, bound)
      raise ValidationError, "#{name} must be a finite number" unless finite_number?(value)
      raise ValidationError, "#{name} must be between -#{bound} and #{bound}" unless value.abs <= bound

      value
    end

    def radius(value)
      return nil if value.nil?
      return value if finite_number?(value) && value.positive?

      raise ValidationError, "radius must be a positive number of meters"
    end

    def ip(value)
      address = text("ip", value)
      # IPAddr also accepts networks ("10.0.0.0/8"); only single addresses are valid here.
      raise ValidationError, "ip must be a valid IP address" if address.include?("/")

      IPAddr.new(address)
      address
    rescue IPAddr::Error
      raise ValidationError, "ip must be a valid IP address"
    end

    def options(value)
      return value if value.is_a?(Hash)

      raise ValidationError, "options must be a Hash"
    end

    def finite_number?(value)
      value.is_a?(Numeric) && !value.is_a?(Complex) && value.to_f.finite?
    end
  end
end
