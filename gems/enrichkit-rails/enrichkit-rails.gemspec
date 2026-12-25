# frozen_string_literal: true

require_relative "lib/enrichkit/rails/version"

Gem::Specification.new do |spec|
  spec.name = "enrichkit-rails"
  spec.version = EnrichKit::Rails::VERSION
  spec.authors = ["Alexey Poimtsev"]
  spec.email = ["alexey.poimtsev@gmail.com"]
  spec.homepage = "https://github.com/alec-c4/enrichkit"
  spec.license = "MIT"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/main/gems/enrichkit-rails"
  spec.summary = "Rails integration for EnrichKit"
  spec.required_ruby_version = ">= 3.3"
  spec.files = Dir.glob(["lib/**/*", "LICENSE.txt"], base: __dir__).select do |path|
    File.file?(File.join(__dir__, path))
  end
  spec.require_paths = ["lib"]
  spec.add_dependency "enrichkit", "~> 0.1.0"
  spec.add_dependency "railties", ">= 7.2"
end
