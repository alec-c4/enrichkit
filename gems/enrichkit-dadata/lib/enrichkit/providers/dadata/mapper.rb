# frozen_string_literal: true

module EnrichKit
  module Providers
    class Dadata
      # Maps DaData JSON into EnrichKit value objects. Fields that have no
      # common counterpart stay available in +details+; quality codes are
      # copied verbatim into +quality+.
      module Mapper
        ADDRESS_IDENTIFIERS = %w[
          fias_id fias_code fias_level kladr_id okato oktmo tax_office
          house_fias_id house_kladr_id house_cadnum flat_fias_id flat_cadnum stead_cadnum geoname_id
        ].freeze
        ADDRESS_QUALITY = %w[qc qc_geo qc_complete qc_house].freeze

        module_function

        def suggestions(payload, context)
          list = payload["suggestions"] if payload.is_a?(Hash)
          invalid!(context) unless list.is_a?(Array) && list.all? { |item| item.is_a?(Hash) && hash_or_nil?(item["data"]) }

          list
        end

        def cleaned(payload, context)
          invalid!(context) unless payload.is_a?(Array) && payload.all?(Hash)

          payload.first
        end

        def location(payload, context)
          invalid!(context) unless payload.is_a?(Hash) && payload.key?("location") && hash_or_nil?(payload["location"])

          payload["location"]
        end

        def suggestion(item, data)
          Suggestion.new(value: item["value"], unrestricted_value: item["unrestricted_value"], data:, details: item)
        end

        def address(data, value: nil)
          data ||= {}
          Address.new(
            value: data["result"] || value,
            postal_code: data["postal_code"],
            country: data["country"],
            country_code: data["country_iso_code"],
            region: data["region_with_type"],
            area: data["area_with_type"],
            city: data["city_with_type"],
            settlement: data["settlement_with_type"],
            street: data["street_with_type"],
            house: data["house"],
            block: data["block"],
            flat: data["flat"],
            latitude: float(data["geo_lat"]),
            longitude: float(data["geo_lon"]),
            timezone: data["timezone"],
            identifiers: pick(data, ADDRESS_IDENTIFIERS),
            quality: pick(data, ADDRESS_QUALITY),
            details: data
          )
        end

        def company(data, country, value: nil)
          data ||= {}
          case country
          when "BY" then company_by(data, value)
          when "KZ" then company_kz(data, value)
          else company_ru(data, value)
          end
        end

        def company_ru(data, value)
          Company.new(
            name: data.dig("name", "short_with_opf") || value,
            full_name: data.dig("name", "full_with_opf"),
            kind: data["type"],
            status: data.dig("state", "status"),
            country: "RU",
            address: data.dig("address", "value"),
            identifiers: pick(data, %w[inn kpp ogrn okpo]),
            details: data
          )
        end

        def company_by(data, value)
          Company.new(
            name: data["short_name_ru"] || data["fio_ru"] || value,
            full_name: data["full_name_ru"],
            kind: data["type"],
            status: data["status"],
            country: "BY",
            address: data["address"],
            identifiers: pick(data, %w[unp]),
            details: data
          )
        end

        def company_kz(data, value)
          Company.new(
            name: data["name_ru"] || value,
            kind: data["type"],
            status: data["status"],
            country: "KZ",
            address: data["address_ru"],
            identifiers: pick(data, %w[bin]),
            details: data
          )
        end

        def bank(data, value: nil)
          data ||= {}
          Bank.new(
            name: data.dig("name", "payment") || value,
            kind: data.dig("opf", "type"),
            status: data.dig("state", "status"),
            country: "RU",
            address: data.dig("address", "value"),
            correspondent_account: data["correspondent_account"],
            identifiers: pick(data, %w[bic swift inn kpp registration_number]),
            details: data
          )
        end

        def person_name(data, value: nil)
          data ||= {}
          PersonName.new(
            value: data["result"] || value,
            surname: data["surname"],
            given_name: data["name"],
            middle_name: data["patronymic"],
            gender: data["gender"],
            quality: data.key?("result") ? pick(data, %w[qc]) : {},
            details: data
          )
        end

        def phone(data)
          PhoneNumber.new(
            source: data["source"],
            value: data["phone"],
            type: data["type"],
            country_code: data["country_code"],
            area_code: data["city_code"],
            number: data["number"],
            extension: data["extension"],
            carrier: data["provider"],
            country: data["country"],
            region: data["region"],
            city: data["city"],
            timezone: data["timezone"],
            quality: pick(data, %w[qc qc_conflict]),
            details: data
          )
        end

        def email(data, value: nil)
          data ||= {}
          EmailAddress.new(
            source: data["source"],
            value: data["email"] || value,
            local: data["local"],
            domain: data["domain"],
            type: data["type"],
            quality: data.key?("email") ? pick(data, %w[qc]) : {},
            details: data
          )
        end

        def extraction(payload, document_type, context)
          valid = payload.is_a?(Hash) && payload["data"].is_a?(Hash) && hash_or_nil?(payload["metadata"])
          invalid!(context) unless valid

          DocumentExtraction.new(
            document_type:,
            fields: payload["data"],
            field_metadata: payload["metadata"] || {},
            details: payload
          )
        end

        def pick(data, keys)
          data.slice(*keys).compact
        end

        def float(value)
          return nil if value.nil? || value == ""

          Float(value, exception: false)
        end

        def hash_or_nil?(value)
          value.nil? || value.is_a?(Hash)
        end

        def invalid!(context)
          raise InvalidResponseError.new("DaData response does not match the documented format",
            provider: :dadata, operation: context, status: 200)
        end
      end
    end
  end
end
