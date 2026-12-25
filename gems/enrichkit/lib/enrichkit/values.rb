# frozen_string_literal: true

module EnrichKit
  # Common attributes:
  # * +identifiers+ - jurisdiction-specific codes keyed by their own scheme name
  #   ("fias_id", "inn", "ogrn", "bic", "unp", "bin"...). EnrichKit does not
  #   pretend these are interchangeable across countries.
  # * +quality+ - the provider's own quality or verification codes, verbatim.
  #   EnrichKit never converts them into a universal score.
  # * +details+ - the provider's complete item, including fields EnrichKit does
  #   not map, so nothing provider-specific is lost.

  Address = Value.define(
    :value, :postal_code, :country, :country_code, :region, :area, :city, :settlement,
    :street, :house, :block, :flat, :latitude, :longitude, :timezone,
    :identifiers, :quality, :details,
    hashes: %i[identifiers quality details]
  )

  Company = Value.define(
    :name, :full_name, :kind, :status, :country, :address, :identifiers, :details,
    hashes: %i[identifiers details]
  )

  Bank = Value.define(
    :name, :kind, :status, :country, :address, :correspondent_account, :identifiers, :details,
    hashes: %i[identifiers details]
  )

  PersonName = Value.define(
    :value, :surname, :given_name, :middle_name, :gender, :quality, :details,
    hashes: %i[quality details]
  )

  PhoneNumber = Value.define(
    :source, :value, :type, :country_code, :area_code, :number, :extension,
    :carrier, :country, :region, :city, :timezone, :quality, :details,
    hashes: %i[quality details]
  )

  EmailAddress = Value.define(
    :source, :value, :local, :domain, :type, :quality, :details,
    hashes: %i[quality details]
  )

  # +field_metadata+ holds what the provider reports per field (for example its
  # own recognition confidence), unchanged.
  DocumentExtraction = Value.define(
    :document_type, :fields, :field_metadata, :details,
    hashes: %i[fields field_metadata details]
  )

  # A suggestion as shown to a user, with the structured +data+ behind it
  # (an Address, Company, Bank, PersonName or EmailAddress).
  Suggestion = Value.define(:value, :unrestricted_value, :data, :details, hashes: %i[details])
end
