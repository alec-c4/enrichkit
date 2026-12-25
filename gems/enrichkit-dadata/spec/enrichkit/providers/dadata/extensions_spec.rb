# frozen_string_literal: true

require "stringio"

RSpec.describe EnrichKit::Providers::Dadata do
  describe "DaData-specific extensions" do
    let(:provider) { dadata }

    describe "#suggest" do
      it "queries any documented dictionary by name with extra parameters" do
        stub = stub_request(:post, "#{SUGGESTIONS}/suggest/fms_unit")
          .with(body: JSON.generate(query: "772-053", count: 2, filters: [{region_code: "77"}]), headers: token_headers)
          .to_return(json_response({"suggestions" => [{"value" => "ОВД ЗАМОСКВОРЕЧЬЕ"}]}))

        response = provider.suggest(:fms_unit, "772-053", count: 2, filters: [{region_code: "77"}])

        expect(stub).to have_been_requested
        expect(response["suggestions"].first["value"]).to eq("ОВД ЗАМОСКВОРЕЧЬЕ")
        expect(response).to be_frozen
      end

      it "refuses dictionary names that could alter the path" do
        expect { provider.suggest("../profile/balance", "x") }
          .to raise_error(EnrichKit::ValidationError, "DaData dictionary name must match /\\A[a-z][a-z0-9_]*\\z/")
      end
    end

    describe "#find_by_id" do
      it "looks up dictionary records by identifier" do
        stub_json(:post, "#{SUGGESTIONS}/findById/delivery", body: {query: "3100400100000"},
          response: {"suggestions" => []})

        expect(provider.find_by_id(:delivery, "3100400100000")).to eq("suggestions" => [])
      end

      it "accepts DaData's KPP filter for branches" do
        stub = stub_json(:post, "#{SUGGESTIONS}/findById/party", body: {query: "7707083893", kpp: "540602001"},
          response: {"suggestions" => []})

        provider.find_by_id(:party, "7707083893", kpp: "540602001")

        expect(stub).to have_been_requested.once
      end
    end

    describe "#geolocate" do
      it "finds the nearest postal units" do
        stub = stub_json(:post, "#{SUGGESTIONS}/geolocate/postal_unit",
          body: {lat: 55.878, lon: 37.653, radius_meters: 1000}, response: {"suggestions" => []})

        provider.geolocate(:postal_unit, lat: 55.878, lon: 37.653, radius_meters: 1000)

        expect(stub).to have_been_requested.once
      end
    end

    describe "#iplocate" do
      it "returns DaData's location payload" do
        stub_json(:post, "#{SUGGESTIONS}/iplocate/address", body: {ip: "46.226.227.20", language: "en"},
          response: {"location" => nil})

        expect(provider.iplocate("46.226.227.20", language: "en")).to eq("location" => nil)
      end
    end

    describe "#find_affiliated" do
      it "searches companies by founder or manager INN" do
        stub = stub_json(:post, "#{SUGGESTIONS}/findAffiliated/party", body: {query: "7736207543", scope: ["FOUNDERS"]},
          response: {"suggestions" => []})

        provider.find_affiliated("7736207543", scope: ["FOUNDERS"])

        expect(stub).to have_been_requested.once
      end
    end

    describe "#find_company_by_email" do
      it "is a paid endpoint that needs the secret key" do
        stub = stub_request(:post, "#{SUGGESTIONS}/findByEmail/company")
          .with(body: JSON.generate(query: "info@example.com"), headers: secret_headers)
          .to_return(json_response({"suggestions" => []}))

        provider.find_company_by_email("info@example.com")

        expect(stub).to have_been_requested.once
      end
    end

    describe "#clean" do
      it "standardizes one value of a documented type" do
        stub = stub_request(:post, "#{CLEANER}/clean/passport")
          .with(body: JSON.generate(["4509 235857"]), headers: secret_headers)
          .to_return(json_response([{"source" => "4509 235857", "series" => "45 09", "number" => "235857", "qc" => 0}]))

        expect(provider.clean(:passport, "4509 235857")).to include("series" => "45 09", "qc" => 0)
        expect(stub).to have_been_requested.once
      end

      it "supports every documented cleaner type" do
        %w[address phone passport name email birthdate vehicle].each do |type|
          stub_json(:post, "#{CLEANER}/clean/#{type}", response: [])
          expect(provider.clean(type, "x")).to be_nil
        end
      end

      it "rejects undocumented types and arrays (one record per request)" do
        expect { provider.clean(:inn, "7707083893") }.to raise_error(EnrichKit::ValidationError, /unsupported cleaner type/)
        expect { provider.clean(:phone, ["1", "2"]) }.to raise_error(EnrichKit::ValidationError, /value must be a String/)
      end
    end

    describe "#clean_record" do
      it "standardizes one composite record" do
        stub = stub_request(:post, "#{CLEANER}/clean")
          .with(body: JSON.generate(structure: %w[NAME PHONE], data: [["Иванов Иван", "8 916 000 00 00"]]),
            headers: secret_headers)
          .to_return(json_response({"structure" => %w[NAME PHONE], "data" => [[{"result" => "Иванов Иван"}, {"phone" => "+7"}]]}))

        record = provider.clean_record(structure: %i[name phone], record: ["Иванов Иван", "8 916 000 00 00"])

        expect(record.first["result"]).to eq("Иванов Иван")
        expect(stub).to have_been_requested.once
      end

      it "enforces DaData's documented record limits" do
        expect { provider.clean_record(structure: %w[NAME NAME], record: %w[a b]) }
          .to raise_error(EnrichKit::ValidationError, "DaData allows at most 1 NAME field per record")
        expect { provider.clean_record(structure: %w[PHONE] * 4, record: %w[1 2 3 4]) }
          .to raise_error(EnrichKit::ValidationError, "DaData allows at most 3 PHONE fields per record")
        expect { provider.clean_record(structure: %w[NAME PHONE], record: ["a"]) }
          .to raise_error(EnrichKit::ValidationError, "record must have one value per structure field")
        expect { provider.clean_record(structure: %w[INN], record: ["1"]) }
          .to raise_error(EnrichKit::ValidationError, /unsupported record field type INN/)
      end
    end

    describe "profile" do
      it "reads the balance with both keys" do
        stub_request(:get, "#{PROFILE}/profile/balance").with(headers: secret_headers)
          .to_return(json_response({"balance" => 9922.3}))

        expect(provider.balance).to eq(9922.3)
      end

      it "reads today's usage statistics" do
        stub_request(:get, "#{PROFILE}/stat/daily").with(headers: secret_headers)
          .to_return(json_response({"date" => "2026-01-01", "services" => {"clean" => 1}}))

        expect(provider.daily_stats["services"]).to eq("clean" => 1)
      end

      it "reads dictionary versions with the API key only" do
        stub_request(:get, "#{PROFILE}/version").with(headers: token_headers)
          .to_return(json_response({"dadata" => {"version" => "1"}}))

        expect(provider.versions.dig("dadata", "version")).to eq("1")
        expect(a_request(:get, "#{PROFILE}/version").with { |request| !request.headers.key?("X-Secret") }).to have_been_made
      end
    end

    describe "#find_brand" do
      it "posts the INN to api.dadata.ru with both keys" do
        stub = stub_request(:post, "#{API}/findById/brand")
          .with(body: JSON.generate(query: "560404424247"), headers: secret_headers)
          .to_return(json_response({"suggestions" => [{"value" => "Пример", "data" => {"domain" => "example.com"}}]}))

        expect(provider.find_brand("560404424247")["suggestions"].first.dig("data", "domain")).to eq("example.com")
        expect(stub).to have_been_requested.once
      end
    end

    describe "document recognition" do
      let(:pdf) { StringIO.new("%PDF-1.4 synthetic") }

      def multipart_part(body, name)
        body[/Content-Disposition: form-data; name="#{name}".*?\r\n\r\n(.*?)\r\n--/m, 1]
      end

      it "uploads a file to a document-specific endpoint and maps the extraction" do
        stub = stub_request(:post, "#{DOCUMENTS}/extract/passport")
          .with(headers: secret_headers) { |request| request.headers["Content-Type"].start_with?("multipart/form-data; boundary=") }
          .to_return(json_response(fixture("extract_passport")))

        extraction = provider.extract_document(:passport, pdf, filename: "scan.pdf")

        expect(stub).to have_been_requested.once
        expect(extraction).to be_a(EnrichKit::DocumentExtraction)
        expect(extraction.document_type).to eq("passport")
        expect(extraction.fields).to include("surname" => "ИВАНОВ")
        expect(extraction.field_metadata.dig("surname", "confidence")).to eq(0.99)
      end

      it "sends the file with its content type" do
        stub_request(:post, "#{DOCUMENTS}/extract/driver_license").to_return(json_response({"data" => {}, "metadata" => {}}))

        provider.extract_document(:driver_license, pdf, filename: "licence.pdf")

        expect(a_request(:post, "#{DOCUMENTS}/extract/driver_license").with { |request|
          request.body.include?("Content-Disposition: form-data; name=\"file\"; filename=\"licence.pdf\"\r\n" \
            "Content-Type: application/pdf\r\n\r\n%PDF-1.4 synthetic")
        }).to have_been_made
      end

      it "uploads a file with a JSON schema to the universal endpoint" do
        schema = {"properties" => {"inn" => {"type" => "string", "description" => "ИНН"}}}
        stub_request(:post, "#{DOCUMENTS}/extract").to_return(json_response({"data" => {"inn" => "7700000000"}, "metadata" => {}}))

        extraction = provider.extract(StringIO.new("\x89PNG synthetic".b), schema:, filename: "details.png")

        expect(extraction.document_type).to be_nil
        expect(extraction.fields).to eq("inn" => "7700000000")
        expect(a_request(:post, "#{DOCUMENTS}/extract").with { |request|
          multipart_part(request.body, "schema") == JSON.generate(schema).b &&
            request.body.include?("Content-Type: image/png")
        }).to have_been_made
      end

      it "supports every documented document type" do
        expect(described_class::DOCUMENT_TYPES).to eq(%w[
          passport international_passport vehicle_registration driver_license birth_certificate
          passport_by passport_kz passport_uz passport_tm passport_kg passport_tj passport_am passport_az
        ])
      end

      it "validates document type, format and size before uploading" do
        expect { provider.extract_document(:snils, pdf, filename: "a.pdf") }
          .to raise_error(EnrichKit::ValidationError, /unsupported document type snils/)
        expect { provider.extract_document(:passport, pdf, filename: "a.docx") }
          .to raise_error(EnrichKit::ValidationError, "DaData accepts PDF, JPG and PNG files only")
        expect { provider.extract_document(:passport, "/etc/passwd", filename: "a.pdf") }
          .to raise_error(EnrichKit::ValidationError, "file must be an IO object")
        expect { provider.extract(pdf, schema: {}, filename: "a.pdf") }
          .to raise_error(EnrichKit::ValidationError, "schema must be a Hash with properties")

        large = StringIO.new("0" * ((20 * 1024 * 1024) + 1))
        expect { provider.extract_document(:passport, large, filename: "a.pdf") }
          .to raise_error(EnrichKit::ValidationError, "file exceeds DaData's 20 MB limit")
        expect(a_request(:any, /docs\.dadata\.ru/)).not_to have_been_made
      end

      it "maps HTTP 413 to ValidationError" do
        stub_request(:post, "#{DOCUMENTS}/extract/passport").to_return(status: 413, body: "")

        expect { provider.extract_document(:passport, pdf, filename: "a.pdf") }.to raise_error(EnrichKit::ValidationError)
      end
    end
  end
end
