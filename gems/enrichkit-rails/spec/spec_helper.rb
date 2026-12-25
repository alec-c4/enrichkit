# frozen_string_literal: true

require "logger"
require "rails"
require "enrichkit/rails"
require "webmock/rspec"

require_relative "support/test_app"
Dir[File.join(__dir__, "support/**/*.rb")].each { |file| require file }

WebMock.disable_net_connect!

RSpec.configure do |config|
  config.example_status_persistence_file_path = ".rspec_status"
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  config.after do
    Rails.application.config.enrichkit.reset!
    EnrichKit::Rails.reset_client!
  end
end
