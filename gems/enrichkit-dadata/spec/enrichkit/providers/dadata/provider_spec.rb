# frozen_string_literal: true

RSpec.describe EnrichKit::Providers::Dadata do
  it_behaves_like "an EnrichKit provider" do
    let(:provider) { dadata }
    let(:secrets) { [API_KEY, SECRET_KEY] }
  end

  it "identifies itself as :dadata" do
    expect(dadata.id).to eq(:dadata)
  end

  it "declares every business operation with explicit coverage" do
    capabilities = dadata.capabilities

    expect(capabilities.operations).to match_array(EnrichKit::Operations::ALL)
    expect(capabilities.fetch("companies.find").countries).to eq(%w[RU BY KZ])
    expect(capabilities.fetch("addresses.normalize").countries).to eq(%w[RU])
    expect(capabilities.fetch("addresses.suggest").countries).to eq(:unknown)
    expect(capabilities.fetch("emails.normalize").countries).to eq(:any)
  end

  it "can be shared by independent clients and tenants" do
    tenant_a = described_class.new(api_key: "tenant-a-key")
    tenant_b = described_class.new(api_key: "tenant-b-key")
    stub_request(:post, "#{SUGGESTIONS}/suggest/bank").to_return(json_response({"suggestions" => []}))

    [tenant_a, tenant_b].map { |provider| Thread.new { EnrichKit::Client.new(provider:).banks.suggest("сбер") } }
      .each(&:join)

    expect(a_request(:post, "#{SUGGESTIONS}/suggest/bank").with(headers: {"Authorization" => "Token tenant-a-key"}))
      .to have_been_made.once
    expect(a_request(:post, "#{SUGGESTIONS}/suggest/bank").with(headers: {"Authorization" => "Token tenant-b-key"}))
      .to have_been_made.once
  end
end
