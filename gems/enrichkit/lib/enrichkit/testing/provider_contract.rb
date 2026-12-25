# frozen_string_literal: true

# Shared RSpec examples for provider packages:
#
#   require "enrichkit/testing/provider_contract"
#
#   RSpec.describe MyProvider do
#     it_behaves_like "an EnrichKit provider" do
#       let(:provider) { MyProvider.new(api_key: "test-key") }
#       let(:secrets) { ["test-key"] }
#     end
#   end
#
# Load it from specs only; it requires RSpec to be loaded first.
RSpec.shared_examples "an EnrichKit provider" do
  let(:secrets) { [] }

  it "has a stable Symbol identifier" do
    expect(provider.id).to be_a(Symbol)
    expect(provider.id).to eq(provider.id)
  end

  it "declares capabilities for known operations only" do
    expect(provider.capabilities).to be_a(EnrichKit::Capabilities)
    expect(provider.capabilities.operations).to all(satisfy { |operation| EnrichKit::Operations.known?(operation) })
  end

  it "answers supports? consistently with its capabilities" do
    EnrichKit::Operations::ALL.each do |operation|
      expect(provider.supports?(operation)).to eq(provider.capabilities.supports?(operation))
    end
  end

  it "raises UnsupportedOperationError for undeclared operations" do
    undeclared = EnrichKit::Operations::ALL - provider.capabilities.operations
    next if undeclared.empty?

    request = EnrichKit::Request.new(operation: undeclared.first, params: {})
    expect { provider.call(request) }.to raise_error(EnrichKit::UnsupportedOperationError)
  end

  it "keeps credentials out of #inspect and #to_s" do
    secrets.each do |secret|
      expect(provider.inspect).not_to include(secret)
      expect(provider.to_s).not_to include(secret)
    end
  end
end
