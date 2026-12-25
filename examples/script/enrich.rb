# frozen_string_literal: true

# Command-line playground for EnrichKit with the unofficial DaData provider.
#
#   cd examples/script && bundle install
#   bundle exec ruby enrich.rb addresses.suggest "москва тверская"
#   bundle exec ruby enrich.rb --paid phones.normalize "+7 916 123 45 67"
#
# Keys are read from the environment, or from examples/.env (see .env.example).
# Every command makes a real request to DaData; billed ones need --paid.

require "enrichkit/dadata"
require "json"
require "optparse"

module EnrichKitExample
  Command = Data.define(:args, :paid, :action)

  def self.command(args, paid: false, &action) = Command.new(args:, paid:, action:)

  # Calls client.GROUP.METHOD with the positional arguments (or the keywords
  # +keywords+ builds from them) and the --country and --limit options.
  # Options the method does not accept are an error, not silently dropped.
  KEYWORD_PARAMETERS = %i[key keyreq].freeze

  def self.business(name, args, paid: false, keywords: nil)
    group, method = name.split(".")
    command(args, paid:) do |client, values, options|
      operation = client.public_send(group).method(method)
      accepted = operation.parameters.filter_map { |type, key| key if KEYWORD_PARAMETERS.include?(type) }
      rejected = options.keys - accepted - [:paid]
      raise ArgumentError, "#{name} does not accept --#{rejected.join(", --")}" if rejected.any?

      positional, named = keywords ? [[], keywords.call(values)] : [values, {}]
      operation.call(*positional, **named, **options.slice(*accepted))
    end
  end

  # Commands that DaData bills per request (standardization, company by email,
  # brand, document recognition) are marked paid.
  COMMANDS = {
    "addresses.suggest" => business("addresses.suggest", %w[QUERY]),
    "addresses.normalize" => business("addresses.normalize", %w[TEXT], paid: true),
    "addresses.geocode" => business("addresses.geocode", %w[TEXT], paid: true),
    "addresses.reverse_geocode" => business("addresses.reverse_geocode", %w[LATITUDE LONGITUDE],
      keywords: ->((latitude, longitude)) { {latitude: Float(latitude), longitude: Float(longitude)} }),
    "addresses.find" => business("addresses.find", %w[ID]),
    "addresses.locate_ip" => business("addresses.locate_ip", %w[IP]),
    "companies.find" => business("companies.find", %w[ID]),
    "companies.suggest" => business("companies.suggest", %w[QUERY]),
    "banks.find" => business("banks.find", %w[ID]),
    "banks.suggest" => business("banks.suggest", %w[QUERY]),
    "names.suggest" => business("names.suggest", %w[QUERY]),
    "names.normalize" => business("names.normalize", %w[TEXT], paid: true),
    "phones.normalize" => business("phones.normalize", %w[PHONE], paid: true),
    "emails.suggest" => business("emails.suggest", %w[QUERY]),
    "emails.normalize" => business("emails.normalize", %w[EMAIL], paid: true),
    "dadata.suggest" => command(%w[DICTIONARY QUERY]) { |c, (d, q), _| c.provider.suggest(d, q) },
    "dadata.find_by_id" => command(%w[DICTIONARY QUERY]) { |c, (d, q), _| c.provider.find_by_id(d, q) },
    "dadata.find_affiliated" => command(%w[INN]) { |c, (inn), _| c.provider.find_affiliated(inn) },
    "dadata.clean" => command(%w[TYPE VALUE], paid: true) { |c, (t, v), _| c.provider.clean(t, v) },
    "dadata.find_company_by_email" => command(%w[EMAIL], paid: true) { |c, (e), _| c.provider.find_company_by_email(e) },
    "dadata.find_brand" => command(%w[INN], paid: true) { |c, (inn), _| c.provider.find_brand(inn) },
    "dadata.extract_document" => command(%w[TYPE FILE], paid: true) do |c, (type, path), _|
      File.open(path, "rb") { |file| c.provider.extract_document(type, file) }
    end,
    "dadata.balance" => command([]) { |c, _, _| {"balance" => c.provider.balance} },
    "dadata.daily_stats" => command([]) { |c, _, _| c.provider.daily_stats },
    "dadata.versions" => command([]) { |c, _, _| c.provider.versions }
  }.freeze

  def self.provider_from_env(env)
    api_key = env["DADATA_API_KEY"].to_s
    raise EnrichKit::ConfigurationError, "Set DADATA_API_KEY in the environment or examples/.env" if api_key.empty?

    secret_key = env["DADATA_SECRET_KEY"].to_s
    EnrichKit::Providers::Dadata.new(api_key:, secret_key: secret_key.empty? ? nil : secret_key)
  end

  # Converts results and value objects into JSON-ready Hashes and Arrays.
  def self.plain(object)
    case object
    when EnrichKit::Result then {"value" => plain(object.value), "metadata" => plain(object.metadata.to_h.except(:raw))}
    when Data then object.to_h.transform_keys(&:to_s).transform_values { |value| plain(value) }
    when Hash then object.to_h { |key, value| [key.to_s, plain(value)] }
    when Array then object.map { |value| plain(value) }
    when Symbol then object.to_s
    else object
    end
  end

  class CLI
    def initialize(client:, out: $stdout, err: $stderr)
      @client = client
      @out = out
      @err = err
    end

    def run(argv)
      options = {}
      parser = option_parser(options)
      name, *args = parser.parse(argv)
      command = COMMANDS[name]
      return usage(parser) if command.nil? || args.size != command.args.size

      if command.paid && !options[:paid]
        @err.puts "#{name} is billed by DaData per request. Repeat with --paid to send it."
        return 1
      end

      @out.puts JSON.pretty_generate(EnrichKitExample.plain(command.action.call(@client, args, options)))
      0
    rescue EnrichKit::Error => e
      @err.puts "#{e.class}: #{e.message}"
      1
    rescue OptionParser::ParseError, ArgumentError => e
      @err.puts e.message
      usage(parser)
    end

    private

    def option_parser(options)
      OptionParser.new do |opts|
        opts.banner = "Usage: enrich.rb [options] COMMAND ARGS..."
        opts.on("--country CODE", "ISO 3166-1 alpha-2 country, e.g. RU, BY, KZ") { |value| options[:country] = value }
        opts.on("--limit N", Integer, "Maximum number of results") { |value| options[:limit] = value }
        opts.on("--paid", "Allow commands that DaData bills per request") { options[:paid] = true }
      end
    end

    def usage(parser)
      @err.puts parser.help, "", "Commands:"
      COMMANDS.each do |name, command|
        @err.puts "  #{[name, *command.args].join(" ")}#{" (billed, needs --paid)" if command.paid}"
      end
      1
    end
  end
end

if $PROGRAM_NAME == __FILE__
  require "dotenv"
  Dotenv.load(File.expand_path("../.env", __dir__))

  begin
    provider = EnrichKitExample.provider_from_env(ENV)
  rescue EnrichKit::ConfigurationError => e
    abort e.message
  end
  exit EnrichKitExample::CLI.new(client: EnrichKit::Client.new(provider:)).run(ARGV)
end
