# frozen_string_literal: true

module EnrichKit
  # Business-operation groups exposed by EnrichKit::Client. Each method
  # validates its input, then delegates to the client's single provider.
  #
  # Every method accepts +options:+, a Hash passed verbatim to the provider for
  # provider-specific parameters (see the provider's documentation).
  module Resources
    class Base
      def initialize(client)
        @client = client
      end

      def inspect
        "#<#{self.class.name}>"
      end

      private

      def perform(operation, params, country: nil, options: {})
        @client.call(operation, params.compact, country:, options:)
      end
    end

    class Addresses < Base
      # Returns a Result whose value is an Array of Suggestion(Address).
      def suggest(query, country: nil, limit: nil, options: {})
        perform("addresses.suggest", {query: Validate.text("query", query), limit: Validate.limit(limit)},
          country:, options:)
      end

      # Parses and standardizes a free-form address. Value: Address or nil.
      def normalize(text, country: nil, options: {})
        perform("addresses.normalize", {text: Validate.text("text", text)}, country:, options:)
      end

      # Finds coordinates for a free-form address. Value: Address or nil.
      def geocode(text, country: nil, options: {})
        perform("addresses.geocode", {text: Validate.text("text", text)}, country:, options:)
      end

      # Addresses near a point. +radius+ is in meters. Value: Array of Address.
      def reverse_geocode(latitude:, longitude:, radius: nil, limit: nil, country: nil, options: {})
        params = {
          latitude: Validate.coordinate("latitude", latitude, 90),
          longitude: Validate.coordinate("longitude", longitude, 180),
          radius: Validate.radius(radius),
          limit: Validate.limit(limit)
        }
        perform("addresses.reverse_geocode", params, country:, options:)
      end

      # Looks an address up by a registry identifier. Value: Array of Address.
      def find(id, country: nil, options: {})
        perform("addresses.find", {id: Validate.text("id", id)}, country:, options:)
      end

      # Approximate location of an IP address. Value: Address or nil.
      def locate_ip(ip, options: {})
        perform("addresses.locate_ip", {ip: Validate.ip(ip)}, options:)
      end
    end

    class Companies < Base
      # Looks a company up by a registry identifier valid in +country+
      # (e.g. INN/OGRN in RU, UNP in BY, BIN in KZ). Value: Array of Company.
      def find(id, country: nil, options: {})
        perform("companies.find", {id: Validate.text("id", id)}, country:, options:)
      end

      # Value: Array of Suggestion(Company).
      def suggest(query, country: nil, limit: nil, options: {})
        perform("companies.suggest", {query: Validate.text("query", query), limit: Validate.limit(limit)},
          country:, options:)
      end
    end

    class Banks < Base
      # Looks a bank up by an identifier (e.g. BIC, SWIFT). Value: Array of Bank.
      def find(id, country: nil, options: {})
        perform("banks.find", {id: Validate.text("id", id)}, country:, options:)
      end

      # Value: Array of Suggestion(Bank).
      def suggest(query, country: nil, limit: nil, options: {})
        perform("banks.suggest", {query: Validate.text("query", query), limit: Validate.limit(limit)},
          country:, options:)
      end
    end

    class Names < Base
      # Value: Array of Suggestion(PersonName).
      def suggest(query, country: nil, limit: nil, options: {})
        perform("names.suggest", {query: Validate.text("query", query), limit: Validate.limit(limit)},
          country:, options:)
      end

      # Splits and standardizes a full name. Value: PersonName or nil.
      def normalize(text, country: nil, options: {})
        perform("names.normalize", {text: Validate.text("text", text)}, country:, options:)
      end
    end

    class Phones < Base
      # Standardizes a phone number and returns the provider's verification
      # codes in +quality+. Value: PhoneNumber or nil.
      def normalize(phone, country: nil, options: {})
        perform("phones.normalize", {phone: Validate.text("phone", phone)}, country:, options:)
      end
    end

    class Emails < Base
      # Value: Array of Suggestion(EmailAddress).
      def suggest(query, limit: nil, options: {})
        perform("emails.suggest", {query: Validate.text("query", query), limit: Validate.limit(limit)}, options:)
      end

      # Corrects and classifies an email address. Value: EmailAddress or nil.
      def normalize(email, options: {})
        perform("emails.normalize", {email: Validate.text("email", email)}, options:)
      end
    end
  end
end
