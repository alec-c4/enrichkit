# frozen_string_literal: true

RSpec.describe EnrichKit::Providers::Dadata do
  describe "HTTP behavior" do
    let(:provider) { dadata }
    let(:client) { EnrichKit::Client.new(provider:) }
    let(:suggest_url) { "#{SUGGESTIONS}/suggest/address" }
    let(:clean_url) { "#{CLEANER}/clean/phone" }

    describe "authentication" do
      it "sends only the API key to suggestions endpoints" do
        stub = stub_request(:post, suggest_url)
          .with(headers: token_headers.merge("Content-Type" => "application/json"))
          .to_return(json_response({"suggestions" => []}))

        client.addresses.suggest("Москва")

        expect(stub).to have_been_requested.once
        expect(a_request(:post, suggest_url).with { |request| !request.headers.key?("X-Secret") }).to have_been_made.once
      end

      it "sends the API key and the secret key to cleaner endpoints" do
        stub = stub_request(:post, clean_url).with(headers: secret_headers).to_return(json_response([]))

        client.phones.normalize("+7 916 000 00 00")

        expect(stub).to have_been_requested.once
      end

      it "fails before any request when a secret-key endpoint has no secret key" do
        provider = described_class.new(api_key: API_KEY)

        expect { EnrichKit::Client.new(provider:).phones.normalize("+7 916 000 00 00") }
          .to raise_error(EnrichKit::ConfigurationError, "DaData secret_key is required for clean/phone")
        expect(a_request(:any, /dadata\.ru/)).not_to have_been_made
      end

      it "requires an API key" do
        expect { described_class.new(api_key: nil) }
          .to raise_error(EnrichKit::ConfigurationError, "DaData api_key is required")
        expect { described_class.new(api_key: "  ") }.to raise_error(EnrichKit::ConfigurationError)
      end

      it "rejects keys that could inject headers" do
        expect { described_class.new(api_key: "key\r\nX-Evil: 1") }
          .to raise_error(EnrichKit::ConfigurationError, "DaData api_key contains invalid characters")
        expect { described_class.new(api_key: API_KEY, secret_key: "s\nx") }
          .to raise_error(EnrichKit::ConfigurationError, "DaData secret_key contains invalid characters")
      end
    end

    describe "transport configuration" do
      it "uses fixed HTTPS endpoints with certificate verification" do
        provider.send(:http).connections.each_value do |connection|
          expect(connection.url_prefix.scheme).to eq("https")
          expect(connection.ssl.verify).to be(true)
        end
      end

      it "applies configurable timeouts, with a longer one for document recognition" do
        custom = dadata(timeout: 3, open_timeout: 1, document_timeout: 120)
        connections = custom.send(:http).connections

        expect(connections[:suggestions].options.timeout).to eq(3)
        expect(connections[:suggestions].options.open_timeout).to eq(1)
        expect(connections[:documents].options.timeout).to eq(120)
      end

      it "rejects non-positive timeouts" do
        expect { dadata(timeout: 0) }.to raise_error(EnrichKit::ConfigurationError, /timeout/)
      end

      it "does not keep credentials in connection default headers" do
        provider.send(:http).connections.each_value do |connection|
          expect(connection.headers.values.join).not_to include(API_KEY)
        end
      end
    end

    describe "error mapping" do
      def stub_status(status, url: suggest_url, body: {"family" => "CLIENT_ERROR", "reason" => "x"}, headers: {})
        stub_request(:post, url).to_return(json_response(body, status:, headers:))
      end

      it "maps 401 to AuthenticationError" do
        stub_status(401)

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::AuthenticationError) { |error|
          expect(error).to have_attributes(status: 401, provider: :dadata, operation: "addresses.suggest")
        }
      end

      it "maps a suggestions 403 to AccessDeniedError with the documented causes" do
        stub_status(403)

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::AccessDeniedError,
          "DaData denied access (HTTP 403): unknown API key, unconfirmed email or exhausted daily limit")
      end

      it "maps a cleaner 403 to AccessDeniedError, not to bad credentials" do
        stub_status(403, url: clean_url)

        expect { client.phones.normalize("+7 916 000 00 00") }.to raise_error(EnrichKit::AccessDeniedError,
          "DaData denied access (HTTP 403): unconfirmed email or insufficient balance")
      end

      it "maps 429 to RateLimitError with Retry-After when present" do
        stub_status(429, headers: {"Retry-After" => "3"})

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::RateLimitError) { |error|
          expect(error.retry_after).to eq(3)
          expect(error).to be_temporary
        }
      end

      it "maps 400 and 413 to ValidationError" do
        stub_status(400)
        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::ValidationError) { |e| expect(e.status).to eq(400) }

        stub_status(413)
        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::ValidationError) { |e| expect(e.status).to eq(413) }
      end

      it "maps 5xx to a temporary ProviderError" do
        stub_status(503)

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::ProviderError) { |error|
          expect(error).to be_temporary
          expect(error.status).to eq(503)
        }
      end

      it "does not follow redirects" do
        stub_request(:post, suggest_url).to_return(status: 302, headers: {"Location" => "https://evil.example/"})

        expect { client.addresses.suggest("Москва") }
          .to raise_error(EnrichKit::InvalidResponseError, "DaData responded with unexpected HTTP 302")
        expect(a_request(:any, "https://evil.example/")).not_to have_been_made
      end

      it "maps malformed JSON to InvalidResponseError" do
        stub_request(:post, suggest_url).to_return(status: 200, body: "<html>oops</html>")

        expect { client.addresses.suggest("Москва") }
          .to raise_error(EnrichKit::InvalidResponseError, "DaData returned malformed JSON")
      end

      it "maps an empty body to InvalidResponseError" do
        stub_request(:post, suggest_url).to_return(status: 200, body: "")

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::InvalidResponseError)
      end

      it "maps a well-formed body of the wrong shape to InvalidResponseError" do
        stub_request(:post, suggest_url).to_return(json_response({"items" => []}))

        expect { client.addresses.suggest("Москва") }
          .to raise_error(EnrichKit::InvalidResponseError, "DaData response does not match the documented format")
      end

      it "maps timeouts to TimeoutError" do
        stub_request(:post, suggest_url).to_timeout

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::TimeoutError, "DaData request timed out")
      end

      it "maps read timeouts to TimeoutError" do
        stub_request(:post, suggest_url).to_raise(Net::ReadTimeout)

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::TimeoutError)
      end

      it "maps connection failures to TransportError" do
        stub_request(:post, suggest_url).to_raise(Errno::ECONNREFUSED)

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::TransportError, "DaData connection failed")
      end
    end

    describe "retries" do
      it "never retries a billable request after a server error" do
        stub = stub_request(:post, clean_url).to_return(status: 500, body: "")

        expect { client.phones.normalize("+7 916 000 00 00") }.to raise_error(EnrichKit::ProviderError)
        expect(stub).to have_been_requested.once
      end

      it "never retries a billable request after a timeout" do
        stub = stub_request(:post, clean_url).to_timeout

        expect { client.phones.normalize("+7 916 000 00 00") }.to raise_error(EnrichKit::TimeoutError)
        expect(stub).to have_been_requested.once
      end

      it "never retries a document upload" do
        stub = stub_request(:post, "#{DOCUMENTS}/extract/passport").to_timeout

        expect { provider.extract_document(:passport, StringIO.new("%PDF-1.4"), filename: "scan.pdf") }
          .to raise_error(EnrichKit::TimeoutError)
        expect(stub).to have_been_requested.once
      end

      it "does not retry free requests either" do
        stub = stub_request(:post, suggest_url).to_return(status: 502, body: "")

        expect { client.addresses.suggest("Москва") }.to raise_error(EnrichKit::ProviderError)
        expect(stub).to have_been_requested.once
      end
    end

    describe "redaction" do
      let(:sensitive) { [API_KEY, SECRET_KEY, "Иванов", "+7 916 123"] }

      def expect_redacted(error)
        text = [error.message, error.inspect, error.full_message(highlight: false), error.cause&.message].join("\n")
        sensitive.each { |value| expect(text).not_to include(value) }
        expect(error.cause).to be_nil
      end

      it "keeps credentials out of provider inspection" do
        expect(provider.inspect).to eq("#<EnrichKit::Providers::Dadata id=dadata>")
        expect(provider.to_s).not_to include(API_KEY)
        expect(provider.instance_variables.map { |ivar| provider.instance_variable_get(ivar).inspect }.join)
          .not_to include(API_KEY)
      end

      it "keeps credentials, inputs and response bodies out of HTTP errors" do
        stub_request(:post, "#{CLEANER}/clean/name")
          .to_return(json_response({"message" => "Bad input: Иванов", "key" => API_KEY}, status: 400))

        client.names.normalize("Иванов Иван")
      rescue EnrichKit::ValidationError => e
        expect_redacted(e)
      end

      it "keeps credentials and inputs out of transport errors" do
        stub_request(:post, clean_url).to_raise(Faraday::ConnectionFailed.new("Failed to open TCP connection (Token #{API_KEY})"))

        client.phones.normalize("+7 916 123 45 67")
      rescue EnrichKit::TransportError => e
        expect_redacted(e)
      end

      it "keeps inputs out of malformed-response errors" do
        stub_request(:post, clean_url).to_return(status: 200, body: "[{\"source\": \"+7 916 123 45 67\"")

        client.phones.normalize("+7 916 123 45 67")
      rescue EnrichKit::InvalidResponseError => e
        expect_redacted(e)
      end
    end
  end
end
