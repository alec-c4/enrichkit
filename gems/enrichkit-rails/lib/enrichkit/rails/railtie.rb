# frozen_string_literal: true

# "rails" loads the ActiveSupport extensions rails/railtie relies on.
require "rails"

module EnrichKit
  module Rails
    # Adds config.enrichkit. No routes, models, middleware or database access,
    # and no provider calls during boot.
    class Railtie < ::Rails::Railtie
      config.enrichkit = Configuration.new

      generators do
        require "generators/enrichkit/install/install_generator"
      end

      # Configuration may change between code reloads in development.
      config.to_prepare { EnrichKit::Rails.reset_client! }
    end
  end
end
