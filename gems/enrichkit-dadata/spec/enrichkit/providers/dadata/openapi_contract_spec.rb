# frozen_string_literal: true

# Checks the adapter against a compact snapshot of DaData's official OpenAPI
# specifications (refresh with `bundle exec rake dadata:openapi`). Brand and
# document endpoints are not covered by OpenAPI and are tested against the
# HTML documentation in extensions_spec.rb.
RSpec.describe EnrichKit::Providers::Dadata::Http do
  let(:snapshot) { fixture("openapi") }
  let(:operations) { snapshot["operations"] }
  let(:documented_families) { %i[suggestions cleaner profile] }

  # Concrete paths (suggest/address) win over templated ones (suggest/{name}).
  def documented(method, url)
    candidates = operations.select { |op| op["method"] == method }
    candidates.find { |op| op["url"] == url } || candidates.find { |op| pattern(op["url"]).match?(url) }
  end

  def pattern(documented_url)
    Regexp.new("\\A#{Regexp.escape(documented_url).gsub(/\\\{[^}]+\\\}/, "[^/]+")}\\z")
  end

  it "uses only paths, methods and hosts that the OpenAPI specifications declare" do
    endpoints = described_class::ENDPOINTS.values.select { |endpoint| documented_families.include?(endpoint.family) }

    endpoints.each do |endpoint|
      url = described_class::FAMILIES.fetch(endpoint.family).url + endpoint.path.gsub("%{name}", "{name}")
      method = (endpoint.verb == :get) ? "GET" : "POST"

      expect(documented(method, url)).not_to be_nil, "#{method} #{url} is not in DaData's OpenAPI"
    end
  end

  it "implements every operation the OpenAPI specifications declare" do
    implemented = described_class::ENDPOINTS.values.filter_map do |endpoint|
      next unless documented_families.include?(endpoint.family)

      method = (endpoint.verb == :get) ? "GET" : "POST"
      [method, described_class::FAMILIES.fetch(endpoint.family).url + endpoint.path.gsub("%{name}", "{name}")]
    end

    operations.each do |op|
      covered = implemented.any? do |method, url|
        method == op["method"] && (url == op["url"] || pattern(url).match?(op["url"]))
      end
      expect(covered).to be(true), "#{op["method"]} #{op["url"]} is documented but not implemented"
    end
  end

  it "sends only request fields declared by the OpenAPI request schemas" do
    stub_request(:post, %r{\Ahttps://(suggestions|cleaner)\.dadata\.ru/}).to_return do |request|
      body = request.uri.host.start_with?("cleaner") ? [] : {"suggestions" => []}
      body = {"location" => nil} if request.uri.path.end_with?("iplocate/address")
      json_response(body)
    end
    client = EnrichKit::Client.new(provider: dadata)

    client.addresses.suggest("Минск", country: "BY", limit: 3)
    client.addresses.normalize("мск сухонска 11")
    client.addresses.reverse_geocode(latitude: 55.8, longitude: 37.6, radius: 50, limit: 2)
    client.addresses.find("77:02:0004008:4143")
    client.addresses.locate_ip("46.226.227.20")
    %w[RU BY KZ].each do |country|
      client.companies.find("7707083893", country:)
      client.companies.suggest("сбер", country:, limit: 2)
    end
    client.banks.find("044525225")
    client.banks.suggest("сбер", limit: 2)
    client.names.suggest("Иван", limit: 2)
    client.names.normalize("Иванов Иван")
    client.phones.normalize("+7 916 000 00 00")
    client.emails.suggest("user@", limit: 2)
    client.emails.normalize("user@example.com")

    WebMock::RequestRegistry.instance.requested_signatures.hash.each_key do |signature|
      url = signature.uri.normalize.to_s.delete_suffix("/").sub(":443", "")
      operation = documented("POST", url)
      expect(operation).not_to be_nil, "POST #{url} is not in DaData's OpenAPI"

      body = JSON.parse(signature.body)
      request = operation["request"]
      if request["type"] == "array"
        expect(body).to all(be_a(String))
      else
        expect(body.keys - request["properties"]).to be_empty, "#{url} sends undeclared #{body.keys - request["properties"]}"
      end
    end
  end

  it "declares the composite-record field types the OpenAPI enum allows" do
    expect(EnrichKit::Providers::Dadata::Extensions::RECORD_TYPES)
      .to match_array(%w[NAME ADDRESS PHONE AS_IS BIRTHDATE EMAIL VEHICLE PASSPORT SIMPLE_PARTY_NAME])
  end
end
