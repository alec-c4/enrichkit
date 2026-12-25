# frozen_string_literal: true

require "json"

module EnrichKit
  module Providers
    class Dadata
      # DaData-specific API methods that have no provider-neutral equivalent.
      # They return DaData's parsed JSON (deep-frozen, string keys), except
      # document recognition, which returns EnrichKit::DocumentExtraction.
      #
      # Extra keyword parameters are sent as documented request fields.
      module Extensions
        CLEANER_TYPES = %w[address phone passport name email birthdate vehicle].freeze

        # Field types of the composite-record cleaner (official OpenAPI enum)
        # and the documented per-record limits.
        RECORD_TYPES = %w[NAME ADDRESS PHONE AS_IS BIRTHDATE EMAIL VEHICLE PASSPORT SIMPLE_PARTY_NAME].freeze
        RECORD_LIMITS = {
          "NAME" => 1, "ADDRESS" => 3, "PHONE" => 3, "EMAIL" => 3, "BIRTHDATE" => 1, "PASSPORT" => 1, "VEHICLE" => 1
        }.freeze

        DOCUMENT_TYPES = %w[
          passport international_passport vehicle_registration driver_license birth_certificate
          passport_by passport_kz passport_uz passport_tm passport_kg passport_tj passport_am passport_az
        ].freeze
        DOCUMENT_CONTENT_TYPES = {
          ".pdf" => "application/pdf", ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg", ".png" => "image/png"
        }.freeze
        MAX_DOCUMENT_BYTES = 20 * 1024 * 1024

        # Suggestions from any documented dictionary: address, party, party_by,
        # party_kz, bank, fio, email, fias, country, currency, postal_unit,
        # fms_unit, fns_unit, fts_unit, court, metro, car_brand, mktu, okved2,
        # okpd2, oktmo, okpdtr_profession, okpdtr_position, medical_position...
        def suggest(dictionary, query, **params)
          http.request(:suggest, name: dictionary.to_s, body: {query: query(query), **params})
        end

        # Record lookup by identifier in a dictionary (address, party, bank,
        # fias, delivery, postal_unit, country, forwarder...).
        def find_by_id(dictionary, query, **params)
          http.request(:find_by_id, name: dictionary.to_s, body: {query: query(query), **params})
        end

        # Nearest records to coordinates: geolocate(:address, lat:, lon:) or
        # geolocate(:postal_unit, lat:, lon:, radius_meters:).
        def geolocate(dictionary, lat:, lon:, **params)
          http.request(:geolocate, name: dictionary.to_s, body: {lat:, lon:, **params})
        end

        def iplocate(ip, **params)
          http.request(:iplocate, body: {ip: Validate.ip(ip), **params})
        end

        # Companies affiliated with a founder or manager INN (Maximum plan).
        def find_affiliated(query, **params)
          http.request(:find_affiliated, body: {query: query(query), **params})
        end

        # Paid per request; requires the secret key.
        def find_company_by_email(email)
          http.request(:find_by_email, body: {query: query(email, name: "email")})
        end

        # Standardizes one value. DaData accepts one record per request.
        # Billed per record; requires the secret key. Returns a Hash or nil.
        def clean(type, value)
          type = type.to_s
          raise ValidationError, "unsupported cleaner type #{type} (#{CLEANER_TYPES.join(", ")})" unless CLEANER_TYPES.include?(type)

          payload = http.request(:clean, name: type, body: [Validate.text("value", value)])
          Mapper.cleaned(payload, "clean/#{type}")
        end

        # Standardizes one composite record, e.g.
        #   clean_record(structure: %w[NAME PHONE], record: ["Иванов Иван", "8 916 000 00 00"])
        # Returns the list of standardized fields.
        def clean_record(structure:, record:)
          types = structure.map { |type| type.to_s.upcase }
          validate_record!(types, record)

          payload = http.request(:clean_record, body: {structure: types, data: [record]})
          rows = payload["data"] if payload.is_a?(Hash)
          Mapper.invalid!("clean") unless rows.is_a?(Array) && rows.first.is_a?(Array)

          rows.first
        end

        def balance
          payload = http.request(:balance)
          Mapper.invalid!("profile/balance") unless payload.is_a?(Hash) && payload["balance"].is_a?(Numeric)

          payload["balance"]
        end

        def daily_stats
          http.request(:daily_stats)
        end

        def versions
          http.request(:versions)
        end

        # Brand by INN (paid per request, not part of the yearly subscription).
        def find_brand(inn)
          http.request(:find_brand, body: {query: query(inn, name: "inn")})
        end

        # Universal document recognition: extracts the fields described by a
        # JSON schema ({"properties" => {...}}). Paid per page.
        def extract(file, schema:, filename: nil, content_type: nil)
          properties = schema["properties"] || schema[:properties] if schema.is_a?(Hash)
          raise ValidationError, "schema must be a Hash with properties" unless properties.is_a?(Hash)

          parts = [document_part(file, filename, content_type),
            {name: "schema", content_type: "application/json", body: JSON.generate(schema)}]
          Mapper.extraction(http.request(:extract, body: parts), nil, "extract")
        end

        # Recognition of a supported document type (see DOCUMENT_TYPES). Paid per page.
        def extract_document(type, file, filename: nil, content_type: nil)
          type = type.to_s
          raise ValidationError, "unsupported document type #{type} (#{DOCUMENT_TYPES.join(", ")})" unless DOCUMENT_TYPES.include?(type)

          payload = http.request(:extract_document, name: type, body: [document_part(file, filename, content_type)])
          Mapper.extraction(payload, type, "extract/#{type}")
        end

        private

        def validate_record!(types, record)
          raise ValidationError, "record must be an Array of Strings" unless record.is_a?(Array) && record.all?(String)
          raise ValidationError, "record must have one value per structure field" unless types.size == record.size && types.any?

          types.each do |type|
            raise ValidationError, "unsupported record field type #{type} (#{RECORD_TYPES.join(", ")})" unless RECORD_TYPES.include?(type)
          end
          types.tally.each do |type, count|
            limit = RECORD_LIMITS[type]
            next unless limit && count > limit

            raise ValidationError, "DaData allows at most #{limit} #{type} field#{"s" if limit > 1} per record"
          end
        end

        def document_part(file, filename, content_type)
          path_like = file.is_a?(String) || (defined?(Pathname) && file.is_a?(Pathname))
          raise ValidationError, "file must be an IO object" if path_like || !file.respond_to?(:read)

          name = File.basename(filename || (file.respond_to?(:path) && file.path) || "document").gsub(/[^\w.-]/, "_")
          type = content_type || DOCUMENT_CONTENT_TYPES[File.extname(name).downcase]
          raise ValidationError, "DaData accepts PDF, JPG and PNG files only" unless DOCUMENT_CONTENT_TYPES.value?(type)

          bytes = file.read(MAX_DOCUMENT_BYTES + 1).to_s
          raise ValidationError, "file is empty" if bytes.empty?
          raise ValidationError, "file exceeds DaData's 20 MB limit" if bytes.bytesize > MAX_DOCUMENT_BYTES

          {name: "file", filename: name, content_type: type, body: bytes}
        end
      end
    end
  end
end
