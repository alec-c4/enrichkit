# frozen_string_literal: true

require "open3"
require "rbconfig"
require "tmpdir"
require_relative "../../tasks/provider_generator"

RSpec.describe ProviderGenerator do
  let(:root) { Dir.mktmpdir("enrichkit-scaffold") }
  let(:repo) { File.expand_path("../..", __dir__) }
  let(:output) { StringIO.new }

  after { FileUtils.remove_entry(root) }

  def generate(name, **options)
    described_class.new(name, root:, templates: File.join(repo, "templates/provider"), out: output,
      author: "Example Author", **options).run
  end

  it "generates a provider gem skeleton under gems/enrichkit-<name>" do
    generate("melissa")
    gem_dir = File.join(root, "gems/enrichkit-melissa")

    expect(Dir.glob("**/*", File::FNM_DOTMATCH, base: gem_dir).select { |path| File.file?(File.join(gem_dir, path)) })
      .to contain_exactly(
        ".rspec", "enrichkit-melissa.gemspec", "LICENSE.txt", "README.md",
        "lib/enrichkit/melissa.rb", "lib/enrichkit/melissa/version.rb", "lib/enrichkit/providers/melissa.rb",
        "spec/spec_helper.rb", "spec/enrichkit/providers/melissa_spec.rb"
      )
    expect(File.read(File.join(gem_dir, "lib/enrichkit/providers/melissa.rb"))).to include("class Melissa")
  end

  it "camelizes multi-word names" do
    generate("google_places")

    expect(File.read(File.join(root, "gems/enrichkit-google_places/lib/enrichkit/providers/google_places.rb")))
      .to include("class GooglePlaces", 'ENV.fetch("GOOGLE_PLACES_API_KEY")')
  end

  it "produces a loadable gemspec with versioned dependencies" do
    generate("melissa")
    spec = Dir.chdir(File.join(root, "gems/enrichkit-melissa")) { Gem::Specification.load("enrichkit-melissa.gemspec") }

    expect(spec.name).to eq("enrichkit-melissa")
    expect(spec.version.to_s).to eq("0.1.0")
    expect(spec.authors).to eq(["Example Author"])
    expect(spec.runtime_dependencies.map { |dep| [dep.name, dep.requirement.to_s] }).to eq([["enrichkit", "~> 0.1.0"]])
    expect(spec.files).to include("lib/enrichkit/providers/melissa.rb", "README.md", "LICENSE.txt")
  end

  it "produces a skeleton whose contract specs pass" do
    generate("melissa")
    gem_dir = File.join(root, "gems/enrichkit-melissa")
    command = [RbConfig.ruby, "-I", File.join(repo, "gems/enrichkit/lib"), "-I", File.join(gem_dir, "lib"),
      "-I", File.join(gem_dir, "spec"), "-S", "rspec", "--format", "progress"]

    stdout, status = Open3.capture2e(*command, chdir: gem_dir)

    expect(status).to be_success, stdout
    expect(stdout).to match(/[1-9]\d* examples, 0 failures/)
  end

  it "refuses invalid names" do
    ["", "Melissa", "1abc", "../evil", "a-b"].each do |name|
      expect { generate(name) }.to raise_error(ProviderGenerator::Error, /Provider name/)
    end
  end

  it "never overwrites an existing package" do
    FileUtils.mkdir_p(File.join(root, "gems/enrichkit-melissa"))
    File.write(File.join(root, "gems/enrichkit-melissa/README.md"), "mine")

    expect { generate("melissa") }.to raise_error(ProviderGenerator::Error, /already exists/)
    expect(File.read(File.join(root, "gems/enrichkit-melissa/README.md"))).to eq("mine")
  end

  it "does not register the gem in the Gemfile but explains how to" do
    File.write(File.join(root, "Gemfile"), "source \"https://rubygems.org\"\n")

    generate("melissa")

    expect(File.read(File.join(root, "Gemfile"))).to eq("source \"https://rubygems.org\"\n")
    expect(output.string).to include('gem "enrichkit-melissa", path: "gems/enrichkit-melissa", require: false')
  end
end
