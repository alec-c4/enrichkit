# frozen_string_literal: true

require "enrichkit/dadata"
require "enrichkit/testing/provider_contract"
require "webmock/rspec"

Dir[File.join(__dir__, "support/**/*.rb")].each { |file| require file }

WebMock.disable_net_connect!

RSpec.configure do |config|
  config.example_status_persistence_file_path = ".rspec_status"
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
  config.include DadataHelpers

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
