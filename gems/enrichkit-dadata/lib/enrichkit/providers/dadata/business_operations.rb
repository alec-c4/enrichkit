# frozen_string_literal: true

module EnrichKit
  module Providers
    class Dadata
      # Maps EnrichKit's provider-neutral operations to DaData endpoints.
      module BusinessOperations
        COMPANY_DICTIONARIES = {"RU" => "party", "BY" => "party_by", "KZ" => "party_kz"}.freeze

        private

        def perform(request)
          case request.operation
          when "addresses.suggest" then address_suggestions(request)
          when "addresses.normalize", "addresses.geocode" then clean_address(request)
          when "addresses.reverse_geocode" then reverse_geocode(request)
          when "addresses.find" then find_addresses(request)
          when "addresses.locate_ip" then locate_ip(request)
          when "companies.find" then companies(request, :find_by_id, query: request.params[:id])
          when "companies.suggest" then companies(request, :suggest, query: request.params[:query])
          when "banks.find" then banks(request, :find_by_id, query: request.params[:id])
          when "banks.suggest" then banks(request, :suggest, query: request.params[:query])
          when "names.suggest" then name_suggestions(request)
          when "names.normalize" then clean_name(request)
          when "phones.normalize" then clean_phone(request)
          when "emails.suggest" then email_suggestions(request)
          when "emails.normalize" then clean_email(request)
          end
        end

        def address_suggestions(request)
          country = request.country || "RU"
          body = query_body(request)
          body["locations"] = [{"country_iso_code" => country}] if country != "RU"
          suggestions(request, :suggest, "address", body, country:) do |item|
            Mapper.suggestion(item, Mapper.address(item["data"], value: item["value"]))
          end
        end

        def clean_address(request)
          cleaned(request, "address", request.params[:text], country: "RU") { |data| Mapper.address(data) }
        end

        def reverse_geocode(request)
          params = request.params
          body = {"lat" => params[:latitude], "lon" => params[:longitude], "radius_meters" => params[:radius],
                  "count" => params[:limit]}.compact
          suggestions(request, :geolocate, "address", body, country: "RU") do |item|
            Mapper.address(item["data"], value: item["value"])
          end
        end

        def find_addresses(request)
          suggestions(request, :find_by_id, "address", {"query" => query(request.params[:id])}, country: "RU") do |item|
            Mapper.address(item["data"], value: item["value"])
          end
        end

        def locate_ip(request)
          payload = http.request(:iplocate, body: merge_options({"ip" => request.params[:ip]}, request),
            context: request.operation)
          location = Mapper.location(payload, request.operation)
          value = location && Mapper.address(location["data"], value: location["value"])
          result(request, value, payload, country: "RU")
        end

        def companies(request, endpoint, query:)
          country = request.country || "RU"
          dictionary = COMPANY_DICTIONARIES.fetch(country)
          body = {"query" => query(query), "count" => request.params[:limit]}.compact
          suggestions(request, endpoint, dictionary, body, country:) do |item|
            company = Mapper.company(item["data"], country, value: item["value"])
            (endpoint == :suggest) ? Mapper.suggestion(item, company) : company
          end
        end

        def banks(request, endpoint, query:)
          body = {"query" => query(query), "count" => request.params[:limit]}.compact
          suggestions(request, endpoint, "bank", body, country: "RU") do |item|
            bank = Mapper.bank(item["data"], value: item["value"])
            (endpoint == :suggest) ? Mapper.suggestion(item, bank) : bank
          end
        end

        def name_suggestions(request)
          suggestions(request, :suggest, "fio", query_body(request), country: "RU") do |item|
            Mapper.suggestion(item, Mapper.person_name(item["data"], value: item["value"]))
          end
        end

        def clean_name(request)
          cleaned(request, "name", request.params[:text], country: "RU") { |data| Mapper.person_name(data) }
        end

        def clean_phone(request)
          cleaned(request, "phone", request.params[:phone], country: request.country) { |data| Mapper.phone(data) }
        end

        def email_suggestions(request)
          suggestions(request, :suggest, "email", query_body(request), country: nil) do |item|
            Mapper.suggestion(item, Mapper.email(item["data"], value: item["value"]))
          end
        end

        def clean_email(request)
          cleaned(request, "email", request.params[:email], country: nil) { |data| Mapper.email(data) }
        end

        def query_body(request)
          {"query" => query(request.params[:query]), "count" => request.params[:limit]}.compact
        end

        def suggestions(request, endpoint, dictionary, body, country:, &)
          payload = http.request(endpoint, name: dictionary, body: merge_options(body, request), context: request.operation)
          values = Mapper.suggestions(payload, request.operation).map(&)
          result(request, values, payload, country:)
        end

        def cleaned(request, type, value, country:)
          payload = http.request(:clean, name: type, body: [value], context: request.operation)
          data = Mapper.cleaned(payload, request.operation)
          result(request, data && yield(data), payload, country:)
        end

        # Provider options override the defaults EnrichKit derives from the request.
        def merge_options(body, request)
          body.merge(request.options.transform_keys(&:to_s))
        end

        def result(request, value, payload, country:)
          Result.new(
            value:,
            metadata: Metadata.new(provider: id, operation: request.operation, country:,
              raw: request.include_raw ? payload : nil)
          )
        end
      end
    end
  end
end
