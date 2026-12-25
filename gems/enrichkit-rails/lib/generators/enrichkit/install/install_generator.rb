# frozen_string_literal: true

require "rails/generators"

module Enrichkit
  module Generators
    # bin/rails generate enrichkit:install
    class InstallGenerator < ::Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      desc "Creates config/initializers/enrichkit.rb. Secrets stay in ENV or Rails credentials."

      def create_initializer
        template "initializer.rb.tt", "config/initializers/enrichkit.rb"
      end
    end
  end
end
