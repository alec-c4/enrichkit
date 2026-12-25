# frozen_string_literal: true

# EnrichKit configuration.
#
# Keep keys out of this file. EnrichKit::Rails.secret reads an environment
# variable first, then Rails credentials (bin/rails credentials:edit):
#
#   dadata:
#     api_key: ...
#     secret_key: ...
#
# Nothing here calls a provider: the client is built on first use of
# EnrichKit::Rails.client.
Rails.application.configure do
  # The provider is built lazily. This example uses the unofficial DaData
  # provider: add `gem "enrichkit-dadata"` to the Gemfile first.
  config.enrichkit.provider = lambda do
    require "enrichkit/dadata"

    EnrichKit::Providers::Dadata.new(
      api_key: EnrichKit::Rails.secret(env: "DADATA_API_KEY", credentials: %i[dadata api_key]),
      # Needed for standardization, profile, brand and document endpoints only.
      secret_key: EnrichKit::Rails.secret(env: "DADATA_SECRET_KEY", credentials: %i[dadata secret_key], required: false)
    )
  end

  # Log one line per call to Rails.logger: provider, operation, outcome and
  # duration. Inputs and results are never logged.
  config.enrichkit.log = true

  # Cache results of the listed operations in Rails.cache. Results can contain
  # personal data: list only operations you are allowed to store.
  # config.enrichkit.cache = {operations: %w[banks.find], expires_in: 12.hours}

  # Publish "request.enrichkit" ActiveSupport notifications with metadata only.
  # config.enrichkit.instrument = true
end
