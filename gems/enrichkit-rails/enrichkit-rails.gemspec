# frozen_string_literal: true

require_relative "lib/enrichkit/rails/version"

Gem::Specification.new do |spec|
  spec.name = "enrichkit-rails"
  spec.version = EnrichKit::Rails::VERSION
  spec.authors = ["Alexey Poimtsev"]
  spec.email = ["alexey.poimtsev@gmail.com"]

  spec.summary = "Optional Rails integration for EnrichKit."
  spec.description = "A lightweight Railtie for EnrichKit: an install generator, configuration from " \
    "environment variables or Rails credentials, a configured client, Rails.logger and " \
    "Rails.cache integration and sanitized ActiveSupport notifications. Provider-neutral."
  spec.homepage = "https://github.com/alec-c4/enrichkit"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/master/gems/enrichkit-rails"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.glob(["lib/**/*.{rb,tt}", "README.md", "LICENSE.txt"], base: __dir__)
  spec.require_paths = ["lib"]

  spec.add_dependency "activesupport", ">= 7.2", "< 9"
  spec.add_dependency "enrichkit", "~> 0.1.0"
  spec.add_dependency "railties", ">= 7.2", "< 9"
end
