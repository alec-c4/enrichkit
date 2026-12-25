# frozen_string_literal: true

require_relative "lib/enrichkit/dadata/version"

Gem::Specification.new do |spec|
  spec.name = "enrichkit-dadata"
  spec.version = EnrichKit::Dadata::VERSION
  spec.authors = ["Alexey Poimtsev"]
  spec.email = ["alexey.poimtsev@gmail.com"]

  spec.summary = "Unofficial DaData.ru provider for EnrichKit."
  spec.description = "An unofficial EnrichKit provider for the DaData.ru API: suggestions, find-by-ID, " \
    "standardization, geocoding, profile, brand and document recognition endpoints. " \
    "Not affiliated with or endorsed by DaData."
  spec.homepage = "https://github.com/alec-c4/enrichkit"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/master/gems/enrichkit-dadata"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.glob(["lib/**/*.rb", "README.md", "LICENSE.txt"], base: __dir__)
  spec.require_paths = ["lib"]

  spec.add_dependency "enrichkit", "~> 0.1.0"
  spec.add_dependency "faraday", ">= 2.0", "< 3"
end
