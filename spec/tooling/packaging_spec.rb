# frozen_string_literal: true

module PackagingSpec
  ROOT = File.expand_path("../..", __dir__)
  PACKAGES = {
    "enrichkit" => {require: "lib/enrichkit.rb", dependencies: {}},
    "enrichkit-dadata" => {
      require: "lib/enrichkit/dadata.rb", dependencies: {"enrichkit" => "~> 0.1.0", "faraday" => ">= 2.0, < 3"}
    },
    "enrichkit-rails" => {
      require: "lib/enrichkit/rails.rb",
      dependencies: {"enrichkit" => "~> 0.1.0", "railties" => ">= 7.2, < 9", "activesupport" => ">= 7.2, < 9"}
    }
  }.freeze
end

RSpec.describe "Gem packaging" do
  let(:root) { PackagingSpec::ROOT }

  PackagingSpec::PACKAGES.each_key do |name|
    describe name do
      let(:expected) { PackagingSpec::PACKAGES.fetch(name) }
      let(:spec) { Dir.chdir(File.join(root, "gems", name)) { Gem::Specification.load("#{name}.gemspec") } }

      it "is versioned 0.1.0 with MIT license, Ruby >= 3.3 and project metadata" do
        expect(spec.version.to_s).to eq("0.1.0")
        expect(spec.license).to eq("MIT")
        expect(spec.required_ruby_version.to_s).to eq(">= 3.3.0")
        expect(spec.metadata).to include("source_code_uri", "changelog_uri", "rubygems_mfa_required" => "true")
      end

      it "links to the repository's default branch, master" do
        expect(spec.metadata["source_code_uri"]).to eq("https://github.com/alec-c4/enrichkit/tree/master/gems/#{name}")
        expect(spec.metadata["changelog_uri"]).to eq("https://github.com/alec-c4/enrichkit/blob/master/CHANGELOG.md")
      end

      it "packages its code, README and license only" do
        expect(spec.files).to include(expected[:require], "README.md", "LICENSE.txt")
        expect(spec.files).to all(match(%r{\A(lib/|README\.md\z|LICENSE\.txt\z)}))
        expect(spec.files.map { |file| File.join(root, "gems", name, file) }).to all(satisfy { |path| File.file?(path) })
      end

      it "declares normal versioned runtime dependencies" do
        dependencies = spec.runtime_dependencies.to_h { |dep| [dep.name, dep.requirement.to_s] }

        expect(dependencies).to eq(expected[:dependencies])
        expect(spec.development_dependencies).to be_empty
      end
    end
  end

  it "keeps the core free of provider and Rails dependencies" do
    core = File.read(File.join(root, "gems/enrichkit/enrichkit.gemspec"))

    expect(core).not_to include("add_dependency")
    expect(Dir.glob(File.join(root, "gems/enrichkit/lib/**/*.rb")).map { |file| File.read(file) }.join)
      .not_to match(/require "(faraday|rails|active_support|enrichkit\/dadata)/)
  end
end
