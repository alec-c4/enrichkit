# frozen_string_literal: true

RSpec.describe EnrichKit::Rails::Railtie do
  let(:config) { Rails.application.config.enrichkit }

  it "is a Railtie, not an Engine" do
    expect(described_class.superclass).to be(Rails::Railtie)
    expect(defined?(EnrichKit::Rails::Engine)).to be_nil
  end

  it "exposes config.enrichkit with privacy-safe defaults" do
    expect(config).to be_a(EnrichKit::Rails::Configuration)
    expect(config).to have_attributes(provider: nil, log: false, cache: nil, instrument: true, include_raw: false)
  end

  it "does not load ActiveRecord or add routes" do
    expect(defined?(ActiveRecord)).to be_nil
    # Only the development routes Rails itself adds (rails/info, welcome page).
    expect(Rails.application.routes.routes.filter_map(&:name)).to all(start_with("rails_"))
  end

  it "does not load any provider" do
    expect(defined?(EnrichKit::Providers::Dadata)).to be_nil
  end
end

RSpec.describe EnrichKit::Rails do
  let(:config) { Rails.application.config.enrichkit }
  let(:provider) { RailsFakeProvider.new }

  describe ".client" do
    it "builds the client lazily from a provider factory and memoizes it" do
      builds = 0
      config.provider = lambda do
        builds += 1
        provider
      end
      expect(builds).to eq(0)

      client = described_class.client

      expect(client).to be_a(EnrichKit::Client)
      expect(client.provider).to be(provider)
      expect(described_class.client).to be(client)
      expect(builds).to eq(1)
    end

    it "accepts a provider instance" do
      config.provider = provider

      expect(described_class.client.provider).to be(provider)
    end

    it "builds the default client once under concurrency" do
      builds = Queue.new
      config.provider = lambda do
        builds << 1
        RailsFakeProvider.new
      end

      Array.new(8) { Thread.new { described_class.client } }.each(&:join)

      expect(builds.size).to eq(1)
    end

    it "explains a missing provider" do
      expect { described_class.client }
        .to raise_error(EnrichKit::ConfigurationError, /config.enrichkit.provider/)
    end

    it "builds independent clients for other tenants" do
      config.provider = provider
      other = RailsFakeProvider.new

      tenant_client = described_class.build_client(provider: other)

      expect(tenant_client.provider).to be(other)
      expect(described_class.client.provider).to be(provider)
    end
  end

  describe ".secret" do
    around do |example|
      original = ENV.fetch("ENRICHKIT_TEST_KEY", nil)
      example.run
    ensure
      original.nil? ? ENV.delete("ENRICHKIT_TEST_KEY") : ENV["ENRICHKIT_TEST_KEY"] = original
    end

    let(:credentials) { ActiveSupport::OrderedOptions.new.merge!(dadata: {api_key: "from-credentials"}) }

    before { allow(Rails.application).to receive(:credentials).and_return(credentials) }

    it "prefers the environment variable" do
      ENV["ENRICHKIT_TEST_KEY"] = "from-env"

      expect(described_class.secret(env: "ENRICHKIT_TEST_KEY", credentials: %i[dadata api_key])).to eq("from-env")
    end

    it "falls back to Rails credentials without modifying them" do
      ENV.delete("ENRICHKIT_TEST_KEY")

      expect(described_class.secret(env: "ENRICHKIT_TEST_KEY", credentials: %i[dadata api_key])).to eq("from-credentials")
      expect(credentials.to_h).to eq(dadata: {api_key: "from-credentials"})
    end

    it "raises without naming any value when a required secret is missing" do
      ENV.delete("ENRICHKIT_TEST_KEY")

      expect { described_class.secret(env: "ENRICHKIT_TEST_KEY", credentials: %i[dadata secret_key]) }
        .to raise_error(EnrichKit::ConfigurationError, "Set ENRICHKIT_TEST_KEY or credentials dadata.secret_key")
    end

    it "returns nil for a missing optional secret" do
      ENV.delete("ENRICHKIT_TEST_KEY")

      expect(described_class.secret(env: "ENRICHKIT_TEST_KEY", credentials: %i[dadata secret_key], required: false)).to be_nil
    end
  end

  describe "notifications" do
    it "publishes sanitized request.enrichkit events" do
      config.provider = provider
      events = []
      callback = ->(event) { events << event }

      ActiveSupport::Notifications.subscribed(callback, "request.enrichkit") do
        described_class.client.companies.find("7707083893", country: "RU")
      end

      expect(events.size).to eq(1)
      expect(events.first.payload).to eq(provider: :fake, operation: "companies.find", country: "RU",
        cached: false, result_count: 1)
    end

    it "can be disabled" do
      config.provider = provider
      config.instrument = false
      events = []

      ActiveSupport::Notifications.subscribed(->(event) { events << event }, "request.enrichkit") do
        described_class.client.banks.find("044525225")
      end

      expect(events).to be_empty
    end
  end

  describe "logging" do
    it "is off unless enabled" do
      config.provider = provider

      expect(described_class.client.instance_variable_get(:@logger)).to be_nil
    end

    it "writes metadata-only lines to Rails.logger when enabled" do
      io = StringIO.new
      allow(Rails).to receive(:logger).and_return(Logger.new(io))
      config.provider = provider
      config.log = true

      described_class.client.phones.normalize("+7 916 123 45 67")

      expect(io.string).to include("enrichkit provider=fake operation=phones.normalize outcome=ok")
      expect(io.string).not_to include("916")
    end
  end

  describe "caching" do
    it "uses Rails.cache only for explicitly listed operations" do
      Rails.cache.clear
      config.provider = provider
      config.cache = {operations: %w[banks.find], expires_in: 60}

      2.times { described_class.client.banks.find("044525225") }
      2.times { described_class.client.companies.find("7707083893") }

      calls = []
      calls << provider.calls.pop until provider.calls.empty?
      expect(calls).to eq(%w[banks.find companies.find companies.find])
    end
  end
end
