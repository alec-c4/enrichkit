# frozen_string_literal: true

RSpec.describe EnrichKit::Providers::Dadata do
  describe "business operations" do
    let(:provider) { dadata }
    let(:client) { EnrichKit::Client.new(provider:) }

    describe "addresses.suggest" do
      it "posts the query and limit to suggest/address and maps suggestions" do
        stub_json(:post, "#{SUGGESTIONS}/suggest/address", body: {query: "мск сухонская", count: 5},
          response: fixture("address_suggestions"))

        result = client.addresses.suggest("мск сухонская", limit: 5)
        suggestion = result.value.first

        expect(result.metadata).to have_attributes(provider: :dadata, operation: "addresses.suggest", country: "RU")
        expect(suggestion).to be_a(EnrichKit::Suggestion)
        expect(suggestion.value).to eq("г Москва, ул Сухонская, д 11, кв 89")
        expect(suggestion.data).to have_attributes(
          value: "г Москва, ул Сухонская, д 11, кв 89", postal_code: "127642", country_code: "RU",
          region: "г Москва", street: "ул Сухонская", house: "11", flat: "89",
          latitude: 55.8782557, longitude: 37.65372
        )
        expect(suggestion.data.identifiers).to include("fias_id" => "f26b876b-6857-4951-b060-ec6559f04a9a")
        expect(suggestion.data.details["metro"].first["name"]).to eq("Бабушкинская")
      end

      it "restricts suggestions to an explicit foreign country" do
        stub_json(:post, "#{SUGGESTIONS}/suggest/address",
          body: {query: "минск", locations: [{country_iso_code: "BY"}]}, response: {"suggestions" => []})

        result = client.addresses.suggest("минск", country: "BY")

        expect(result).to be_empty
        expect(result.metadata.country).to eq("BY")
      end

      it "lets explicit provider options override the country filter" do
        stub = stub_json(:post, "#{SUGGESTIONS}/suggest/address",
          body: {query: "гомель", locations: [{country: "*"}]}, response: {"suggestions" => []})

        client.addresses.suggest("гомель", country: "BY", options: {locations: [{country: "*"}]})

        expect(stub).to have_been_requested.once
      end

      it "rejects queries longer than DaData's documented 300 characters" do
        expect { client.addresses.suggest("я" * 301) }
          .to raise_error(EnrichKit::ValidationError, "query must be at most 300 characters for DaData")
      end
    end

    describe "addresses.normalize and addresses.geocode" do
      it "posts a single address to clean/address and keeps quality codes verbatim" do
        stub_json(:post, "#{CLEANER}/clean/address", body: ["мск сухонска 11/-89"], response: fixture("clean_address"))

        address = client.addresses.normalize("мск сухонска 11/-89").value

        expect(address.value).to eq("г Москва, ул Сухонская, д 11, кв 89")
        expect(address.quality).to eq("qc" => 0, "qc_geo" => 0, "qc_complete" => 0, "qc_house" => 2)
        expect(address.details["unknown_future_field"]).to eq("kept")
      end

      it "geocodes through the same documented endpoint" do
        stub_json(:post, "#{CLEANER}/clean/address", body: ["мск сухонска 11"], response: fixture("clean_address"))

        address = client.addresses.geocode("мск сухонска 11").value

        expect([address.latitude, address.longitude]).to eq([55.8782557, 37.65372])
        expect(address.quality["qc_geo"]).to eq(0)
      end

      it "returns nil for an empty cleaner response" do
        stub_json(:post, "#{CLEANER}/clean/address", response: [])

        expect(client.addresses.normalize("???").value).to be_nil
      end

      it "is documented as Russia-only" do
        expect { client.addresses.normalize("Unter den Linden 1", country: "DE") }
          .to raise_error(EnrichKit::UnsupportedOperationError, "dadata does not support addresses.normalize for DE")
      end
    end

    describe "addresses.reverse_geocode" do
      it "posts coordinates to geolocate/address" do
        stub_json(:post, "#{SUGGESTIONS}/geolocate/address",
          body: {lat: 55.878, lon: 37.653, radius_meters: 50, count: 1}, response: fixture("address_suggestions"))

        addresses = client.addresses.reverse_geocode(latitude: 55.878, longitude: 37.653, radius: 50, limit: 1).value

        expect(addresses.first).to be_a(EnrichKit::Address)
        expect(addresses.first.street).to eq("ул Сухонская")
      end
    end

    describe "addresses.find" do
      it "posts the identifier to findById/address" do
        stub_json(:post, "#{SUGGESTIONS}/findById/address", body: {query: "77:02:0004008:4143"},
          response: fixture("address_suggestions"))

        expect(client.addresses.find("77:02:0004008:4143").value.first.postal_code).to eq("127642")
      end
    end

    describe "addresses.locate_ip" do
      it "posts the IP to iplocate/address" do
        stub_json(:post, "#{SUGGESTIONS}/iplocate/address", body: {ip: "46.226.227.20"}, response: fixture("iplocate"))

        address = client.addresses.locate_ip("46.226.227.20").value

        expect(address).to have_attributes(value: "г Краснодар", city: "г Краснодар", country_code: "RU")
      end

      it "returns nil when DaData cannot locate the IP" do
        stub_json(:post, "#{SUGGESTIONS}/iplocate/address", response: {"location" => nil})

        expect(client.addresses.locate_ip("10.0.0.1")).to be_empty
      end
    end

    describe "companies" do
      it "finds Russian companies by INN or OGRN in findById/party" do
        stub_json(:post, "#{SUGGESTIONS}/findById/party", body: {query: "7707083893"}, response: fixture("party"))

        company = client.companies.find("7707083893", country: "RU").value.first

        expect(company).to have_attributes(
          name: "ПАО СБЕРБАНК", full_name: "ПУБЛИЧНОЕ АКЦИОНЕРНОЕ ОБЩЕСТВО \"СБЕРБАНК РОССИИ\"",
          kind: "LEGAL", status: "ACTIVE", country: "RU", address: "г Москва, ул Вавилова, д 19"
        )
        expect(company.identifiers).to eq("inn" => "7707083893", "kpp" => "773601001",
          "ogrn" => "1027700132195", "okpo" => "00032537")
      end

      it "defaults to Russia when no country is given" do
        stub_json(:post, "#{SUGGESTIONS}/findById/party", response: fixture("party"))

        expect(client.companies.find("7707083893").metadata.country).to eq("RU")
      end

      it "finds Belarusian companies by UNP in findById/party_by" do
        stub_json(:post, "#{SUGGESTIONS}/findById/party_by", body: {query: "190000001"}, response: fixture("party_by"))

        company = client.companies.find("190000001", country: "BY").value.first

        expect(company).to have_attributes(name: "ООО \"ПРИМЕР\"", country: "BY", status: "ACTIVE")
        expect(company.identifiers).to eq("unp" => "190000001")
      end

      it "finds Kazakh companies by BIN in findById/party_kz" do
        stub_json(:post, "#{SUGGESTIONS}/findById/party_kz", body: {query: "000000000001"}, response: fixture("party_kz"))

        company = client.companies.find("000000000001", country: "KZ").value.first

        expect(company).to have_attributes(name: "ТОО \"ПРИМЕР\"", country: "KZ", address: "г. Алматы, ул. Примерная, 1")
        expect(company.identifiers).to eq("bin" => "000000000001")
      end

      it "refuses countries DaData has no company registry for" do
        expect { client.companies.find("123", country: "DE") }.to raise_error(EnrichKit::UnsupportedOperationError)
      end

      it "suggests companies per country" do
        stub_json(:post, "#{SUGGESTIONS}/suggest/party", body: {query: "сбербанк", count: 3}, response: fixture("party"))
        stub_json(:post, "#{SUGGESTIONS}/suggest/party_kz", body: {query: "пример"}, response: fixture("party_kz"))

        expect(client.companies.suggest("сбербанк", limit: 3).value.first.data.name).to eq("ПАО СБЕРБАНК")
        expect(client.companies.suggest("пример", country: "KZ").value.first.data.country).to eq("KZ")
      end

      it "returns an empty result when nothing is found" do
        stub_json(:post, "#{SUGGESTIONS}/findById/party", response: {"suggestions" => []})

        expect(client.companies.find("0000000000")).to be_empty
      end
    end

    describe "banks" do
      it "finds banks in findById/bank" do
        stub_json(:post, "#{SUGGESTIONS}/findById/bank", body: {query: "044525225"}, response: fixture("bank"))

        bank = client.banks.find("044525225").value.first

        expect(bank).to have_attributes(name: "ПАО СБЕРБАНК", kind: "BANK", status: "ACTIVE", country: "RU",
          correspondent_account: "30101810400000000225", address: "г Москва, ул Вавилова, д 19")
        expect(bank.identifiers).to eq("bic" => "044525225", "swift" => "SABRRUMM", "inn" => "7707083893",
          "kpp" => "773601001", "registration_number" => "1481")
      end

      it "suggests banks in suggest/bank" do
        stub_json(:post, "#{SUGGESTIONS}/suggest/bank", body: {query: "сбер"}, response: fixture("bank"))

        expect(client.banks.suggest("сбер").value.first.data).to be_a(EnrichKit::Bank)
      end
    end

    describe "names" do
      it "suggests names in suggest/fio" do
        stub_json(:post, "#{SUGGESTIONS}/suggest/fio", body: {query: "Иван"}, response: fixture("fio"))

        name = client.names.suggest("Иван").value.first.data

        expect(name).to have_attributes(surname: "Иванов", given_name: "Иван", middle_name: "Иванович", gender: "MALE")
      end

      it "normalizes names in clean/name" do
        stub_json(:post, "#{CLEANER}/clean/name", body: ["иванов иван"], response: fixture("clean_name"))

        name = client.names.normalize("иванов иван").value

        expect(name).to have_attributes(value: "Иванов Иван", surname: "Иванов", given_name: "Иван", gender: "М")
        expect(name.quality).to eq("qc" => 0)
        expect(name.details["result_genitive"]).to eq("Иванова Ивана")
      end
    end

    describe "phones.normalize" do
      it "posts one phone to clean/phone" do
        stub_json(:post, "#{CLEANER}/clean/phone", body: ["+7 916 000 00 00"], response: fixture("clean_phone"))

        phone = client.phones.normalize("+7 916 000 00 00").value

        expect(phone).to have_attributes(value: "+7 916 000-00-00", type: "Мобильный", country_code: "7",
          area_code: "916", number: "0000000", carrier: "ПАО \"Пример\"", timezone: "UTC+3")
        expect(phone.quality).to eq("qc" => 0, "qc_conflict" => 0)
      end
    end

    describe "emails" do
      it "suggests emails in suggest/email" do
        stub_json(:post, "#{SUGGESTIONS}/suggest/email", body: {query: "user@"}, response: fixture("email_suggestions"))

        expect(client.emails.suggest("user@").value.first.data).to have_attributes(local: "user", domain: "example.com")
      end

      it "normalizes emails in clean/email" do
        stub_json(:post, "#{CLEANER}/clean/email", body: ["user@example/com"], response: fixture("clean_email"))

        email = client.emails.normalize("user@example/com").value

        expect(email).to have_attributes(source: "user@example/com", value: "user@example.com", type: "PERSONAL")
        expect(email.quality).to eq("qc" => 4)
      end
    end

    describe "raw responses" do
      it "keeps the parsed response only when the client asks for it" do
        stub_json(:post, "#{CLEANER}/clean/email", response: fixture("clean_email"))

        expect(client.emails.normalize("user@example/com").metadata.raw).to be_nil
        raw = EnrichKit::Client.new(provider:, include_raw: true).emails.normalize("user@example/com").metadata.raw
        expect(raw).to eq(fixture("clean_email"))
      end
    end
  end
end
