# frozen_string_literal: true

require_relative "lib/enrichkit/version"

Gem::Specification.new do |spec|
  spec.name = "enrichkit"
  spec.version = EnrichKit::VERSION
  spec.authors = ["Alexey Poimtsev"]
  spec.email = ["alexey.poimtsev@gmail.com"]
  spec.homepage = "https://github.com/alec-c4/enrichkit"
  spec.license = "MIT"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/main/gems/enrichkit"
  spec.summary = "Data validation and enrichment toolkit"
  spec.required_ruby_version = ">= 3.3"
  spec.files = Dir.glob(["lib/**/*", "LICENSE.txt"], base: __dir__).select do |path|
    File.file?(File.join(__dir__, path))
  end
  spec.require_paths = ["lib"]
end
