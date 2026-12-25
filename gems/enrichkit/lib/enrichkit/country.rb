# frozen_string_literal: true

module EnrichKit
  # Country codes are ISO 3166-1 alpha-2 strings, upper case ("RU", "KZ").
  module Country
    PATTERN = /\A[A-Z]{2}\z/

    module_function

    # Returns the normalized code, nil for nil, or raises +error_class+.
    def normalize(value, error_class: ValidationError)
      return nil if value.nil?

      code = value.to_s.strip.upcase
      return code if PATTERN.match?(code)

      raise error_class, "Country must be an ISO 3166-1 alpha-2 code, got #{value.to_s.length} characters"
    end
  end
end
