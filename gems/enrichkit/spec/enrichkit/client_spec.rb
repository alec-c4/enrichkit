# frozen_string_literal: true

require "logger"
require "stringio"

RSpec.describe EnrichKit::Client do
  let(:provider) { FakeProvider.new }
  let(:client) { described_class.new(provider:) }

  def last_request
    provider.recorded.last
  end

  describe "configuration" do
    it "requires an explicit provider" do
      expect { described_class.new(provider: nil) }.to raise_error(EnrichKit::ConfigurationError, /provider/)
    end

    it "rejects objects that do not implement the provider contract" do
      expect { described_class.new(provider: Object.new) }
        .to raise_error(EnrichKit::ConfigurationError, /id, capabilities, call/)
    end

    it "exposes the configured provider" do
      expect(client.provider).to be(provider)
    end

    it "inspects without provider internals" do
      expect(client.inspect).to eq("#<EnrichKit::Client provider=fake>")
    end
  end

  describe "business operations" do
    {
      -> { client.addresses.suggest("Москва, Тверская", limit: 5) } =>
        ["addresses.suggest", {query: "Москва, Тверская", limit: 5}],
      -> { client.addresses.normalize("мск тверская 15", country: "ru") } =>
        ["addresses.normalize", {text: "мск тверская 15"}],
      -> { client.addresses.geocode("мск сухонская 11") } => ["addresses.geocode", {text: "мск сухонская 11"}],
      -> { client.addresses.reverse_geocode(latitude: 55.75, longitude: 37.61, radius: 50, limit: 3) } =>
        ["addresses.reverse_geocode", {latitude: 55.75, longitude: 37.61, radius: 50, limit: 3}],
      -> { client.addresses.find("95dbf7fb-0dd4-4a04-8100-4f6c847564b5") } =>
        ["addresses.find", {id: "95dbf7fb-0dd4-4a04-8100-4f6c847564b5"}],
      -> { client.addresses.locate_ip("46.226.227.20") } => ["addresses.locate_ip", {ip: "46.226.227.20"}],
      -> { client.companies.find("7707083893", country: "RU") } => ["companies.find", {id: "7707083893"}],
      -> { client.companies.suggest("Сбербанк") } => ["companies.suggest", {query: "Сбербанк"}],
      -> { client.banks.find("044525225") } => ["banks.find", {id: "044525225"}],
      -> { client.banks.suggest("сбер") } => ["banks.suggest", {query: "сбер"}],
      -> { client.names.suggest("Викт") } => ["names.suggest", {query: "Викт"}],
      -> { client.names.normalize("Иванов Иван") } => ["names.normalize", {text: "Иванов Иван"}],
      -> { client.phones.normalize("+7 916 123 45 67") } => ["phones.normalize", {phone: "+7 916 123 45 67"}],
      -> { client.emails.suggest("anton@") } => ["emails.suggest", {query: "anton@"}],
      -> { client.emails.normalize("serega@yandex/ru") } => ["emails.normalize", {email: "serega@yandex/ru"}]
    }.each do |invocation, (operation, params)|
      it "sends #{operation} with validated params" do
        result = instance_exec(&invocation)

        expect(result).to be_a(EnrichKit::Result)
        expect(result.operation).to eq(operation)
        expect(last_request).to have_attributes(operation:, params:)
      end
    end

    it "normalizes the country context to upper case" do
      client.companies.find("7707083893", country: :ru)

      expect(last_request.country).to eq("RU")
    end

    it "passes provider-specific options through untouched" do
      client.addresses.suggest("Москва", options: {"language" => "en"})

      expect(last_request.options).to eq("language" => "en")
    end

    it "returns empty successful results as such" do
      expect(client.companies.find("0000000000")).to be_empty
      expect(client.emails.normalize("nobody@example.com").value).to be_nil
    end
  end

  describe "input validation" do
    it "rejects blank or non-string text before calling the provider" do
      expect { client.addresses.suggest("   ") }.to raise_error(EnrichKit::ValidationError, /query must not be blank/)
      expect { client.phones.normalize(79_161_234_567) }.to raise_error(EnrichKit::ValidationError, /phone must be a String/)
      expect(provider.recorded).to be_empty
    end

    it "rejects invalid limits" do
      expect { client.addresses.suggest("Москва", limit: 0) }
        .to raise_error(EnrichKit::ValidationError, /limit must be a positive Integer/)
      expect { client.addresses.suggest("Москва", limit: "5") }.to raise_error(EnrichKit::ValidationError)
    end

    it "rejects out-of-range or non-numeric coordinates" do
      expect { client.addresses.reverse_geocode(latitude: 91, longitude: 0) }
        .to raise_error(EnrichKit::ValidationError, /latitude must be between -90 and 90/)
      expect { client.addresses.reverse_geocode(latitude: 0, longitude: -181) }
        .to raise_error(EnrichKit::ValidationError, /longitude must be between -180 and 180/)
      expect { client.addresses.reverse_geocode(latitude: "55.7", longitude: 37) }
        .to raise_error(EnrichKit::ValidationError, /latitude must be a finite number/)
      expect { client.addresses.reverse_geocode(latitude: Float::NAN, longitude: 37) }
        .to raise_error(EnrichKit::ValidationError, /latitude must be a finite number/)
      expect { client.addresses.reverse_geocode(latitude: 55, longitude: 37, radius: -1) }
        .to raise_error(EnrichKit::ValidationError, /radius must be a positive number/)
    end

    it "rejects malformed IP addresses" do
      expect { client.addresses.locate_ip("999.1.1.1") }.to raise_error(EnrichKit::ValidationError, /ip must be a valid IP address/)
      expect { client.addresses.locate_ip("10.0.0.0/8") }.to raise_error(EnrichKit::ValidationError, /ip must be a valid IP address/)
    end

    it "rejects malformed countries" do
      expect { client.companies.find("7707083893", country: "Russia") }
        .to raise_error(EnrichKit::ValidationError, /ISO 3166-1 alpha-2/)
    end

    it "rejects non-hash provider options" do
      expect { client.addresses.suggest("Москва", options: "language=en") }
        .to raise_error(EnrichKit::ValidationError, /options must be a Hash/)
    end

    it "does not echo rejected input in validation messages" do
      client.phones.normalize("")
    rescue EnrichKit::ValidationError => e
      expect(e.message).to eq("phone must not be blank")
    end
  end

  describe "capabilities" do
    let(:provider) { FakeProvider.new(capabilities: {"addresses.normalize" => ["RU"], "emails.normalize" => :any}) }

    it "refuses operations the provider does not declare, without calling it" do
      expect { client.banks.find("044525225") }
        .to raise_error(EnrichKit::UnsupportedOperationError, "fake does not support banks.find")
      expect(provider.recorded).to be_empty
    end

    it "refuses countries the provider's coverage explicitly excludes" do
      expect { client.addresses.normalize("Unter den Linden 1, Berlin", country: "DE") }
        .to raise_error(EnrichKit::UnsupportedOperationError, "fake does not support addresses.normalize for DE")
    end

    it "answers capability questions" do
      expect(client.supports?("addresses.normalize", country: "RU")).to be(true)
      expect(client.supports?(:"addresses.normalize", country: "DE")).to be(false)
      expect(client.supports?("banks.find")).to be(false)
    end
  end

  describe "provider results" do
    it "rejects providers that do not return an EnrichKit::Result" do
      bad = FakeProvider.new
      bad.define_singleton_method(:call) { |_request| {"value" => 1} }

      expect { described_class.new(provider: bad).emails.normalize("a@example.com") }
        .to raise_error(EnrichKit::InvalidResponseError, /fake returned Hash instead of EnrichKit::Result/)
    end

    it "asks providers for the raw response only when configured" do
      expect(client.emails.normalize("a@example.com").metadata.raw).to be_nil
      raw_client = described_class.new(provider:, include_raw: true)

      expect(raw_client.emails.normalize("a@example.com").metadata.raw).to eq("echo" => "emails.normalize")
    end
  end

  describe "independent instances" do
    it "keeps clients with different providers and credentials apart under concurrency" do
      tenants = Array.new(4) do |index|
        FakeProvider.new(id: :"tenant#{index}", api_key: "key-#{index}") { |request| [request.params[:query]] }
      end
      clients = tenants.map { |tenant| described_class.new(provider: tenant) }

      threads = clients.each_with_index.flat_map do |tenant_client, index|
        Array.new(5) { |n| Thread.new { tenant_client.companies.suggest("t#{index}-q#{n}") } }
      end
      results = threads.map(&:value)

      results.each do |result|
        tenant_index = result.provider.to_s.delete_prefix("tenant")
        expect(result.value.first).to start_with("t#{tenant_index}-")
      end
      expect(tenants.map { |tenant| tenant.recorded.size }).to eq([5, 5, 5, 5])
    end
  end

  describe "logging" do
    let(:io) { StringIO.new }
    let(:client) { described_class.new(provider:, logger: Logger.new(io)) }

    it "logs operation metadata without inputs or outputs" do
      client.phones.normalize("+7 916 123 45 67")

      expect(io.string).to match(/enrichkit provider=fake operation=phones.normalize outcome=ok duration_ms=\d/)
      expect(io.string).not_to include("916")
    end

    it "logs failures by error class only" do
      failing = FakeProvider.new { raise EnrichKit::AccessDeniedError.new("Access denied", status: 403) }
      described_class.new(provider: failing, logger: Logger.new(io)).names.normalize("Иванов Иван")
    rescue EnrichKit::AccessDeniedError
      expect(io.string).to include("outcome=error error=EnrichKit::AccessDeniedError")
      expect(io.string).not_to include("Иванов")
    end
  end

  describe "instrumentation" do
    let(:events) { [] }
    let(:instrumenter) do
      recorder = events
      Class.new do
        define_method(:instrument) do |name, payload, &block|
          result = block.call(payload)
          recorder << [name, payload.dup]
          result
        end
      end.new
    end

    it "publishes sanitized operation metadata" do
      described_class.new(provider:, instrumenter:).companies.find("7707083893", country: "RU")

      expect(events).to eq([
        ["request.enrichkit", {provider: :fake, operation: "companies.find", country: "RU", cached: false, result_count: 0}]
      ])
    end
  end
end
