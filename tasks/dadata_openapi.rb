# frozen_string_literal: true

require "json"
require "net/http"
require "uri"
require "yaml"

# Builds the compact snapshot of DaData's official OpenAPI specifications used
# by the enrichkit-dadata contract specs: servers, paths, methods and request
# body property names. Run `bundle exec rake dadata:openapi` to refresh it.
module DadataOpenapi
  SOURCES = %w[
    https://dadata.ru/files/openapi/suggestions.yml
    https://dadata.ru/files/openapi/cleaner.yml
    https://dadata.ru/files/openapi/profile.yml
  ].freeze

  module_function

  def snapshot(documents)
    operations = documents.flat_map do |source, spec|
      server = spec.fetch("servers").first.fetch("url")
      spec.fetch("paths").flat_map do |path, methods|
        methods.filter_map do |verb, operation|
          next unless operation.is_a?(Hash)

          schema = operation.dig("requestBody", "content", "application/json", "schema")
          {
            "source" => source,
            "method" => verb.upcase,
            "url" => server + path,
            "request" => describe(resolve(spec, schema), spec)
          }
        end
      end
    end
    {"sources" => documents.keys, "operations" => operations.sort_by { |op| [op["url"], op["method"]] }}
  end

  def describe(schema, spec)
    return nil unless schema

    case schema["type"]
    when "array" then {"type" => "array", "items" => resolve(spec, schema["items"])&.fetch("type", nil)}
    else {"type" => "object", "properties" => (schema["properties"] || {}).keys.sort}
    end
  end

  def resolve(spec, schema)
    return schema unless schema.is_a?(Hash) && schema["$ref"]

    spec.dig(*schema["$ref"].delete_prefix("#/").split("/"))
  end

  def fetch(url)
    response = Net::HTTP.get_response(URI(url))
    raise "#{url}: HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    YAML.safe_load(response.body)
  end

  def refresh(output)
    documents = SOURCES.to_h { |url| [url, fetch(url)] }
    File.write(output, JSON.pretty_generate(snapshot(documents)) + "\n")
  end
end
