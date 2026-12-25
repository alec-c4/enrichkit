# frozen_string_literal: true

require_relative "lib/enrichkit/version"

Gem::Specification.new do |spec|
  spec.name = "enrichkit"
  spec.version = EnrichKit::VERSION
  spec.authors = ["Alexey Poimtsev"]
  spec.email = ["alexey.poimtsev@gmail.com"]

  spec.summary = "Provider-neutral Ruby toolkit for data validation, normalization, suggestions and enrichment."
  spec.description = "EnrichKit defines a small, explicit API for data quality providers: " \
    "addresses, companies, banks, names, phones and emails, with immutable results, " \
    "a provider contract and a privacy-safe error taxonomy. Providers ship as separate gems."
  spec.homepage = "https://github.com/alec-c4/enrichkit"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/master/gems/enrichkit"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.glob(["lib/**/*.rb", "README.md", "LICENSE.txt"], base: __dir__)
  spec.require_paths = ["lib"]
end
