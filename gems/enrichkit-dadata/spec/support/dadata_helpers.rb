# frozen_string_literal: true

require "json"

# Synthetic credentials and fixtures only: never real keys or personal data.
API_KEY = "test-api-key-0123456789"
SECRET_KEY = "test-secret-key-9876543210"

SUGGESTIONS = "https://suggestions.dadata.ru/suggestions/api/4_1/rs"
CLEANER = "https://cleaner.dadata.ru/api/v1"
PROFILE = "https://dadata.ru/api/v2"
API = "https://api.dadata.ru"
DOCUMENTS = "https://docs.dadata.ru/api/v1"

module DadataHelpers
  def dadata(**options)
    EnrichKit::Providers::Dadata.new(api_key: API_KEY, secret_key: SECRET_KEY, **options)
  end

  def fixture(name)
    JSON.parse(File.read(File.join(__dir__, "..", "fixtures", "#{name}.json")))
  end

  def json_response(body, status: 200, headers: {})
    {status:, body: JSON.generate(body), headers: {"Content-Type" => "application/json"}.merge(headers)}
  end

  def token_headers
    {"Authorization" => "Token #{API_KEY}", "Accept" => "application/json"}
  end

  def secret_headers
    token_headers.merge("X-Secret" => SECRET_KEY)
  end

  def stub_json(method, url, response:, body: nil)
    stub = stub_request(method, url)
    # Hash bodies are compared as JSON objects (key order and key type do not matter).
    stub = stub.with(body: body.is_a?(Hash) ? body : JSON.generate(body)) if body
    stub.to_return(json_response(response))
  end
end
