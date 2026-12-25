# frozen_string_literal: true

RSpec.describe EnrichKit::Result do
  let(:metadata) { EnrichKit::Metadata.new(provider: :fake, operation: "emails.normalize", country: nil) }

  it "exposes a single value as a one-element list" do
    email = EnrichKit::EmailAddress.new(value: "a@example.com")
    result = described_class.new(value: email, metadata:)

    expect(result.values).to eq([email])
    expect(result).not_to be_empty
    expect(result.provider).to eq(:fake)
    expect(result.operation).to eq("emails.normalize")
  end

  it "treats nil as an empty successful result" do
    result = described_class.new(value: nil, metadata:)

    expect(result).to be_empty
    expect(result.values).to eq([])
  end

  it "treats an empty list as an empty successful result" do
    expect(described_class.new(value: [], metadata:)).to be_empty
  end

  it "freezes list values" do
    expect(described_class.new(value: [1], metadata:).value).to be_frozen
  end

  it "omits the raw response unless it was requested" do
    expect(metadata.raw).to be_nil
  end

  it "deep-freezes the raw response when kept" do
    meta = EnrichKit::Metadata.new(provider: :fake, operation: "emails.normalize", raw: [{"email" => "a@example.com"}])

    expect(meta.raw.first).to be_frozen
  end

  it "keeps the raw response out of #inspect" do
    meta = EnrichKit::Metadata.new(provider: :fake, operation: "emails.normalize", raw: [{"email" => "secret@example.com"}])

    expect(meta.inspect).not_to include("secret@example.com")
    expect(meta.inspect).to include("raw=[FILTERED]")
  end
end

RSpec.describe EnrichKit::Request do
  it "carries the operation, frozen params, country and provider options" do
    request = described_class.new(operation: "addresses.suggest", params: {query: "Москва"}, country: "RU",
      options: {"language" => "en"})

    expect(request).to have_attributes(operation: "addresses.suggest", country: "RU", include_raw: false)
    expect(request.params).to be_frozen
    expect(request.options).to eq("language" => "en")
  end

  it "keeps parameters out of #inspect" do
    request = described_class.new(operation: "phones.normalize", params: {phone: "+7 916 000-00-00"})

    expect(request.inspect).not_to include("916")
    expect(request.inspect).to include("phones.normalize")
  end
end
