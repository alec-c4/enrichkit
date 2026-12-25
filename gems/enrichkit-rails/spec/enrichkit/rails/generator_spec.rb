# frozen_string_literal: true

require "rails/generators"
require "tmpdir"
require "generators/enrichkit/install/install_generator"

RSpec.describe Enrichkit::Generators::InstallGenerator do
  let(:destination) { Dir.mktmpdir("enrichkit-generator") }
  let(:initializer) { File.join(destination, "config/initializers/enrichkit.rb") }

  after { FileUtils.remove_entry(destination) }

  def run_generator
    described_class.start([], destination_root: destination, quiet: true)
  end

  it "creates a valid initializer" do
    run_generator

    expect(File).to exist(initializer)
    expect { RubyVM::InstructionSequence.compile(File.read(initializer)) }.not_to raise_error
  end

  it "reads keys from the environment or credentials and contains no secrets" do
    run_generator
    content = File.read(initializer)

    expect(content).to include('EnrichKit::Rails.secret(env: "DADATA_API_KEY", credentials: %i[dadata api_key])')
    expect(content).not_to match(/api_key:\s*"[^"]+"/)
    expect(content).not_to match(/secret_key:\s*"[^"]+"/)
  end

  it "does not overwrite an existing initializer" do
    FileUtils.mkdir_p(File.dirname(initializer))
    File.write(initializer, "# custom\n")

    described_class.start(["--skip"], destination_root: destination, quiet: true)

    expect(File.read(initializer)).to eq("# custom\n")
  end

  it "is registered as enrichkit:install" do
    expect(Rails::Generators.find_by_namespace("enrichkit:install")).to be(described_class)
  end
end
