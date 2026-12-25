# frozen_string_literal: true

RSpec.describe EnrichKit::Value do
  let(:value_classes) do
    [EnrichKit::Address, EnrichKit::Company, EnrichKit::Bank, EnrichKit::PersonName, EnrichKit::PhoneNumber,
      EnrichKit::EmailAddress, EnrichKit::DocumentExtraction, EnrichKit::Suggestion]
  end

  it "builds every value object with all attributes optional" do
    value_classes.each do |klass|
      expect(klass.new.to_h.values.compact).to be_empty.or(all(be_a(Hash)))
    end
  end

  it "rejects unknown attributes instead of dropping them" do
    expect { EnrichKit::Address.new(colour: "red") }.to raise_error(ArgumentError, /colour/)
  end

  it "deep-freezes provider details so results cannot be mutated by callers" do
    address = EnrichKit::Address.new(details: {"metro" => [{"name" => "Бабушкинская"}]})

    expect(address).to be_frozen
    expect(address.details).to be_frozen
    expect(address.details["metro"].first["name"]).to be_frozen
    expect { address.details["metro"] << {} }.to raise_error(FrozenError)
  end

  it "keeps provider data as given, without inventing scores" do
    phone = EnrichKit::PhoneNumber.new(value: "+7 916 000-00-00", quality: {"qc" => 7})

    expect(phone.quality).to eq("qc" => 7)
    expect(phone).not_to respond_to(:confidence)
  end

  it "defaults collection attributes to empty frozen hashes" do
    company = EnrichKit::Company.new(name: "ООО Ромашка")

    expect(company.identifiers).to eq({})
    expect(company.identifiers).to be_frozen
    expect(company.details).to eq({})
  end

  it "supports value equality" do
    first = EnrichKit::EmailAddress.new(value: "a@example.com")
    second = EnrichKit::EmailAddress.new(value: "a@example.com")

    expect(first).to eq(second)
    expect(first).not_to be(second)
  end

  it "wraps a domain value in a suggestion" do
    address = EnrichKit::Address.new(value: "г Москва")
    suggestion = EnrichKit::Suggestion.new(value: "г Москва", unrestricted_value: "Россия, г Москва", data: address)

    expect(suggestion.data).to be(address)
  end

  it "keeps document fields and per-field provider metadata apart" do
    extraction = EnrichKit::DocumentExtraction.new(
      document_type: "passport", fields: {"surname" => "ИВАНОВ"}, field_metadata: {"surname" => {"confidence" => 0.99}}
    )

    expect(extraction.fields).to eq("surname" => "ИВАНОВ")
    expect(extraction.field_metadata.dig("surname", "confidence")).to eq(0.99)
  end
end
