# frozen_string_literal: true

RSpec.describe EnrichKit::Error do
  it "roots every library error in EnrichKit::Error" do
    [
      EnrichKit::ConfigurationError, EnrichKit::ValidationError, EnrichKit::UnsupportedOperationError,
      EnrichKit::ProviderError, EnrichKit::AuthenticationError, EnrichKit::AccessDeniedError,
      EnrichKit::RateLimitError, EnrichKit::InvalidResponseError, EnrichKit::TransportError,
      EnrichKit::TimeoutError
    ].each { |klass| expect(klass.ancestors).to include(described_class) }
  end

  it "classifies provider-side failures under ProviderError" do
    [EnrichKit::AuthenticationError, EnrichKit::AccessDeniedError, EnrichKit::RateLimitError,
      EnrichKit::InvalidResponseError].each { |klass| expect(klass.ancestors).to include(EnrichKit::ProviderError) }
  end

  it "classifies timeouts as transport failures" do
    expect(EnrichKit::TimeoutError.ancestors).to include(EnrichKit::TransportError)
  end

  it "does not shadow Ruby's ::Timeout::Error" do
    expect(EnrichKit::TimeoutError).not_to be(::Timeout::Error)
  end

  it "exposes safe context attributes" do
    error = EnrichKit::RateLimitError.new("Too many requests", provider: :fake, operation: "addresses.suggest",
      status: 429, code: "rate_limited", retry_after: 2)

    expect(error).to have_attributes(provider: :fake, operation: "addresses.suggest", status: 429,
      code: "rate_limited", retry_after: 2, message: "Too many requests")
  end

  it "marks transport failures, rate limits and 5xx responses as temporary" do
    expect(EnrichKit::TransportError.new("down")).to be_temporary
    expect(EnrichKit::TimeoutError.new("slow")).to be_temporary
    expect(EnrichKit::RateLimitError.new("slow down", status: 429)).to be_temporary
    expect(EnrichKit::ProviderError.new("boom", status: 503)).to be_temporary
  end

  it "marks invalid input, credentials, access and contract failures as permanent" do
    expect(EnrichKit::ValidationError.new("bad")).not_to be_temporary
    expect(EnrichKit::AuthenticationError.new("no key", status: 401)).not_to be_temporary
    expect(EnrichKit::AccessDeniedError.new("denied", status: 403)).not_to be_temporary
    expect(EnrichKit::InvalidResponseError.new("garbage", status: 200)).not_to be_temporary
    expect(EnrichKit::ProviderError.new("odd", status: 404)).not_to be_temporary
  end

  it "inspects as class, safe attributes and message only" do
    error = EnrichKit::AccessDeniedError.new("Access denied", provider: :fake, operation: "phones.normalize", status: 403)

    expect(error.inspect).to eq(
      "#<EnrichKit::AccessDeniedError: Access denied (provider=fake operation=phones.normalize status=403)>"
    )
  end
end
