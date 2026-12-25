# frozen_string_literal: true

# Specs for repository tooling (provider scaffold, packaging). Package specs
# live in each gem's own spec/ directory.
RSpec.configure do |config|
  config.example_status_persistence_file_path = "tmp/.rspec_status"
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
end
