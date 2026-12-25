# frozen_string_literal: true

require "enrichkit/testing/provider_contract"

RSpec.describe FakeProvider do
  it_behaves_like "an EnrichKit provider" do
    let(:provider) { described_class.new(api_key: "fake-key-123") }
    let(:secrets) { ["fake-key-123"] }
  end

  it "rejects undeclared operations through the Provider mixin" do
    provider = described_class.new(capabilities: {"emails.normalize" => :any})
    request = EnrichKit::Request.new(operation: "banks.find", params: {id: "044525225"})

    expect { provider.call(request) }.to raise_error(EnrichKit::UnsupportedOperationError, /fake does not support banks.find/)
  end
end
