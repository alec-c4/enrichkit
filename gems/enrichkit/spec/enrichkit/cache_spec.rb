# frozen_string_literal: true

RSpec.describe EnrichKit::Cache do
  let(:store_class) do
    Class.new do
      attr_reader :data, :options

      def initialize
        @data = {}
        @options = {}
      end

      def fetch(key, **options)
        @options[key] = options
        return @data[key] if @data.key?(key)

        @data[key] = yield
      end
    end
  end
  let(:store) { store_class.new }
  let(:provider) { FakeProvider.new { |request| [request.params[:id]] } }

  it "is opt-in: clients do not cache by default" do
    client = EnrichKit::Client.new(provider:)
    2.times { client.banks.find("044525225") }

    expect(provider.recorded.size).to eq(2)
  end

  it "caches only the operations explicitly listed" do
    cache = described_class.new(store:, operations: ["banks.find"], expires_in: 3600)
    client = EnrichKit::Client.new(provider:, cache:)

    2.times { client.banks.find("044525225") }
    2.times { client.companies.find("7707083893") }

    expect(provider.recorded.map(&:operation)).to eq(["banks.find", "companies.find", "companies.find"])
    expect(store.options.values).to all(eq(expires_in: 3600))
  end

  it "builds keys that do not contain the input" do
    cache = described_class.new(store:, operations: ["names.normalize"])
    EnrichKit::Client.new(provider:, cache:).names.normalize("Иванов Иван")

    key = store.data.keys.first
    expect(key).to match(/\Aenrichkit:v1:fake:names.normalize:[0-9a-f]{64}\z/)
    expect(key).not_to include("Иванов")
  end

  it "separates entries by provider, country, params and options" do
    cache = described_class.new(store:, operations: ["companies.find"])
    client = EnrichKit::Client.new(provider:, cache:)

    client.companies.find("1", country: "RU")
    client.companies.find("1", country: "KZ")
    client.companies.find("2", country: "RU")
    client.companies.find("1", country: "RU", options: {"kpp" => "1"})
    EnrichKit::Client.new(provider: FakeProvider.new(id: :other), cache:).companies.find("1", country: "RU")

    expect(store.data.size).to eq(5)
  end

  it "requires an explicit list of known operations" do
    expect { described_class.new(store:, operations: []) }.to raise_error(EnrichKit::ConfigurationError, /operations/)
    expect { described_class.new(store:, operations: ["banks.teleport"]) }
      .to raise_error(EnrichKit::ConfigurationError, /banks.teleport/)
  end

  it "requires a store with #fetch" do
    expect { described_class.new(store: Object.new, operations: ["banks.find"]) }
      .to raise_error(EnrichKit::ConfigurationError, /fetch/)
  end

  it "never caches results that kept the raw response" do
    cache = described_class.new(store:, operations: ["banks.find"])
    client = EnrichKit::Client.new(provider:, cache:, include_raw: true)

    2.times { client.banks.find("044525225") }

    expect(provider.recorded.size).to eq(2)
    expect(store.data).to be_empty
  end

  it "reports cache hits to instrumentation" do
    events = []
    instrumenter = Object.new
    instrumenter.define_singleton_method(:instrument) do |_name, payload, &block|
      block.call(payload).tap { events << payload[:cached] }
    end
    cache = described_class.new(store:, operations: ["banks.find"])
    client = EnrichKit::Client.new(provider:, cache:, instrumenter:)

    2.times { client.banks.find("044525225") }

    expect(events).to eq([false, true])
  end
end
