# frozen_string_literal: true

RSpec.describe EnrichKit::Capabilities do
  subject(:capabilities) do
    described_class.new(
      "addresses.normalize" => ["RU"],
      "emails.normalize" => :any,
      "phones.normalize" => :unknown
    )
  end

  it "lists the declared operations" do
    expect(capabilities.operations).to contain_exactly("addresses.normalize", "emails.normalize", "phones.normalize")
  end

  it "accepts operation names as symbols" do
    expect(capabilities.supports?(:"addresses.normalize")).to be(true)
  end

  it "does not support undeclared operations" do
    expect(capabilities.supports?("banks.find")).to be(false)
    expect(capabilities.coverage("banks.find", "RU")).to be(false)
  end

  it "reports explicit country coverage" do
    expect(capabilities.coverage("addresses.normalize", "RU")).to be(true)
    expect(capabilities.coverage("addresses.normalize", "de")).to be(false)
  end

  it "reports unknown coverage as nil rather than guessing" do
    expect(capabilities.coverage("phones.normalize", "DE")).to be_nil
  end

  it "treats jurisdiction-neutral operations as covering every country" do
    expect(capabilities.coverage("emails.normalize", "BR")).to be(true)
  end

  it "supports an operation for a country unless coverage explicitly excludes it" do
    expect(capabilities.supports?("addresses.normalize", country: "RU")).to be(true)
    expect(capabilities.supports?("addresses.normalize", country: "DE")).to be(false)
    expect(capabilities.supports?("phones.normalize", country: "DE")).to be(true)
  end

  it "exposes per-operation capability records" do
    expect(capabilities.fetch("addresses.normalize")).to eq(
      EnrichKit::Capability.new(operation: "addresses.normalize", countries: ["RU"])
    )
  end

  it "rejects operations outside the EnrichKit catalog" do
    expect { described_class.new("addresses.teleport" => :any) }
      .to raise_error(EnrichKit::ConfigurationError, /unknown operation "addresses.teleport"/)
  end

  it "rejects malformed country declarations" do
    expect { described_class.new("addresses.normalize" => ["Russia"]) }
      .to raise_error(EnrichKit::ConfigurationError, /ISO 3166-1 alpha-2/)
    expect { described_class.new("addresses.normalize" => []) }
      .to raise_error(EnrichKit::ConfigurationError, /at least one country/)
  end

  it "is immutable" do
    expect(capabilities).to be_frozen
    expect(capabilities.fetch("addresses.normalize").countries).to be_frozen
  end
end
