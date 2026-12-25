# frozen_string_literal: true

require "json"
require "stringio"
require "webmock/rspec"
require_relative "../../examples/script/enrich"

module ExampleScriptSpec
  SUGGESTIONS = "https://suggestions.dadata.ru/suggestions/api/4_1/rs/"
  CLEANER = "https://cleaner.dadata.ru/api/v1/"
end

RSpec.describe EnrichKitExample::CLI do
  let(:out) { StringIO.new }
  let(:err) { StringIO.new }
  let(:provider) { EnrichKit::Providers::Dadata.new(api_key: "example-api-key", secret_key: "example-secret-key") }
  let(:cli) { described_class.new(client: EnrichKit::Client.new(provider:), out:, err:) }

  def stub_post(url, response, body: nil)
    stub = stub_request(:post, url)
    stub = stub.with(body: body) if body
    stub.to_return(status: 200, body: JSON.generate(response), headers: {"Content-Type" => "application/json"})
  end

  it "prints a business operation's result as JSON" do
    stub_post("#{ExampleScriptSpec::SUGGESTIONS}suggest/address",
      {"suggestions" => [{"value" => "г Москва, ул Тверская", "unrestricted_value" => "Москва", "data" => {}}]})

    expect(cli.run(["addresses.suggest", "москва тверская"])).to eq(0)
    expect(JSON.parse(out.string).dig("value", 0, "value")).to eq("г Москва, ул Тверская")
  end

  it "passes --country and --limit to the operation" do
    stub = stub_post("#{ExampleScriptSpec::SUGGESTIONS}suggest/party_kz", {"suggestions" => []}, body: {query: "казмунай", count: 2})

    expect(cli.run(["--country", "KZ", "--limit", "2", "companies.suggest", "казмунай"])).to eq(0)
    expect(stub).to have_been_requested
    expect(JSON.parse(out.string)["value"]).to eq([])
  end

  it "rejects an option the operation does not accept" do
    expect(cli.run(["--limit", "2", "companies.find", "7707083893"])).to eq(1)
    expect(err.string).to include("companies.find does not accept --limit")
    expect(a_request(:any, /dadata/)).not_to have_been_made
  end

  it "converts coordinates for reverse geocoding" do
    stub = stub_post("#{ExampleScriptSpec::SUGGESTIONS}geolocate/address", {"suggestions" => []}, body: {lat: 55.75, lon: 37.61})

    expect(cli.run(["addresses.reverse_geocode", "55.75", "37.61"])).to eq(0)
    expect(stub).to have_been_requested
  end

  it "refuses a billed command without --paid and sends nothing" do
    expect(cli.run(["phones.normalize", "+7 916 000 00 00"])).to eq(1)
    expect(err.string).to include("billed").and include("--paid")
    expect(a_request(:any, /dadata/)).not_to have_been_made
  end

  it "runs a billed command with --paid" do
    stub_post("#{ExampleScriptSpec::CLEANER}clean/phone", [{"source" => "+7 916 000 00 00", "phone" => "+7 916 000-00-00", "qc" => 0}])

    expect(cli.run(["--paid", "phones.normalize", "+7 916 000 00 00"])).to eq(0)
    expect(JSON.parse(out.string).dig("value", "value")).to eq("+7 916 000-00-00")
  end

  it "runs DaData-specific methods" do
    stub_post("#{ExampleScriptSpec::SUGGESTIONS}findById/delivery", {"suggestions" => [{"value" => "3100400100000"}]},
      body: {query: "3100400100000"})

    expect(cli.run(["dadata.find_by_id", "delivery", "3100400100000"])).to eq(0)
    expect(JSON.parse(out.string).dig("suggestions", 0, "value")).to eq("3100400100000")
  end

  it "prints usage for an unknown command or wrong arguments" do
    expect(cli.run(["addresses.teleport", "x"])).to eq(1)
    expect(cli.run(["addresses.reverse_geocode", "55.7"])).to eq(1)
    expect(err.string.scan("Usage:").size).to eq(2)
    expect(err.string).to include("addresses.reverse_geocode LATITUDE LONGITUDE")
  end

  it "reports EnrichKit errors without leaking credentials" do
    stub_request(:post, "#{ExampleScriptSpec::SUGGESTIONS}suggest/bank").to_return(status: 403, body: "{}")

    expect(cli.run(["banks.suggest", "сбер"])).to eq(1)
    expect(err.string).to include("EnrichKit::AccessDeniedError")
    expect(err.string).not_to include("example-api-key")
  end

  describe ".provider_from_env" do
    it "builds a DaData provider from the environment" do
      provider = EnrichKitExample.provider_from_env("DADATA_API_KEY" => "key", "DADATA_SECRET_KEY" => "")

      expect(provider).to be_a(EnrichKit::Providers::Dadata)
    end

    it "names the missing variable" do
      expect { EnrichKitExample.provider_from_env({}) }
        .to raise_error(EnrichKit::ConfigurationError, /DADATA_API_KEY/)
    end
  end
end
