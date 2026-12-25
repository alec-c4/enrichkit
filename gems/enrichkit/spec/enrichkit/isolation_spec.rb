# frozen_string_literal: true

RSpec.describe EnrichKit do
  it "loads the core without Rails, ActiveSupport, Faraday or any provider" do
    expect(defined?(::Rails)).to be_nil
    expect(defined?(::ActiveSupport)).to be_nil
    expect(defined?(::Faraday)).to be_nil
    expect(defined?(EnrichKit::Providers::Dadata)).to be_nil
  end
end
