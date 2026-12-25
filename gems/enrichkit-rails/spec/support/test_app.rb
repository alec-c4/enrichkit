# frozen_string_literal: true

# The smallest Rails application that boots the Railtie: no ActiveRecord,
# no database, no routes.
module EnrichKitTestApp
  class Application < Rails::Application
    config.root = File.expand_path("../tmp/app", __dir__)
    config.eager_load = false
    config.logger = Logger.new(nil)
    config.secret_key_base = "test-secret-key-base"
    config.cache_store = :memory_store
    config.active_support.deprecation = :silence
  end
end

EnrichKitTestApp::Application.initialize!
