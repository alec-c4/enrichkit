# frozen_string_literal: true

require "open3"
require "rbconfig"

RSpec.describe EnrichKit::Rails do
  it "loads with a plain require \"enrichkit/rails\", before Rails is required" do
    lib = File.expand_path("../../../lib", __dir__)
    core = File.expand_path("../../../../enrichkit/lib", __dir__)
    script = 'require "enrichkit/rails"; print defined?(EnrichKit::Rails::Railtie)'

    output, status = Open3.capture2e(RbConfig.ruby, "-I", core, "-I", lib, "-e", script)

    expect(status).to be_success, output
    expect(output).to eq("constant")
  end
end
