# frozen_string_literal: true

require "rake"
require "fileutils"
require "rubocop/rake_task"

ROOT = __dir__
GEM_DIRS = Dir.glob(File.join(ROOT, "gems/*")).select { |dir| Dir.glob(File.join(dir, "*.gemspec")).any? }.sort

def gemspec_for(dir)
  path = Dir.glob(File.join(dir, "*.gemspec")).first
  Gem::Specification.load(path) || abort("Invalid gemspec: #{path}")
end

desc "Run every package's specs and the tooling specs, each in its own process so the core is tested in isolation"
task :spec do
  suites = GEM_DIRS.select { |dir| Dir.exist?(File.join(dir, "spec")) } + [ROOT]
  failures = suites.reject do |dir|
    puts "\n== #{(dir == ROOT) ? "tooling" : File.basename(dir)}"
    Dir.chdir(dir) { system("bundle", "exec", "rspec") }
  end
  abort "Specs failed: #{failures.map { |dir| File.basename(dir) }.join(", ")}" if failures.any?
end

RuboCop::RakeTask.new

desc "Build all gems into pkg/"
task :build do
  output_dir = File.join(ROOT, "pkg")
  FileUtils.mkdir_p(output_dir)

  GEM_DIRS.each do |dir|
    spec = gemspec_for(dir)
    Dir.chdir(dir) do
      sh "gem", "build", "#{spec.name}.gemspec", "--output", File.join(output_dir, "#{spec.full_name}.gem")
    end
  end
end

namespace :verify do
  desc "Install the built gems into an isolated bundle and require them (needs network for public dependencies)"
  task install: :build do
    require "tmpdir"

    Dir.mktmpdir("enrichkit-install") do |dir|
      cache = File.join(dir, "vendor/cache")
      FileUtils.mkdir_p(cache)
      packages = GEM_DIRS.map { |gem_dir| gemspec_for(gem_dir) }
      packages.each { |spec| FileUtils.cp(File.join(ROOT, "pkg", "#{spec.full_name}.gem"), cache) }

      # Built packages come from vendor/cache, everything else from rubygems.org:
      # no path dependencies and no access to the development bundle. Public
      # dependencies are named without versions because Bundler only fetches
      # remote metadata for gems the Gemfile names; their constraints still come
      # from the built gemspecs.
      names = packages.map(&:name)
      public_deps = packages.flat_map(&:runtime_dependencies).map(&:name).uniq - names
      File.write(File.join(dir, "Gemfile"), <<~GEMFILE)
        source "https://rubygems.org"
        #{packages.map { |spec| %(gem "#{spec.name}", "#{spec.version}") }.join("\n")}
        #{public_deps.map { |name| %(gem "#{name}") }.join("\n")}
      GEMFILE
      File.write(File.join(dir, "check.rb"), <<~'RUBY')
        require "enrichkit"
        require "enrichkit/dadata"
        require "enrichkit/rails"
        EnrichKit::Client.new(provider: EnrichKit::Providers::Dadata.new(api_key: "verify"))
        local = $LOADED_FEATURES.grep(%r{/enrichkit}).select { |path| path.include?("/gems/enrichkit") && !path.include?(ENV.fetch("BUNDLE_PATH")) }
        abort "Loaded EnrichKit from the source tree: #{local.first}" if local.any?
        puts "Installed and required: " + Gem.loaded_specs.values_at("enrichkit", "enrichkit-dadata", "enrichkit-rails").map(&:full_name).join(", ")
      RUBY

      env = {"BUNDLE_GEMFILE" => File.join(dir, "Gemfile"), "BUNDLE_PATH" => File.join(dir, "bundle")}
      Bundler.with_unbundled_env do
        Dir.chdir(dir) do
          sh env, "bundle", "install", "--quiet"
          sh env, "bundle", "exec", "ruby", "check.rb"
        end
      end
    end
  end
end

namespace :dadata do
  desc "Refresh the DaData OpenAPI contract snapshot from dadata.ru (network)"
  task :openapi do
    require_relative "tasks/dadata_openapi"
    DadataOpenapi.refresh(File.join(ROOT, "gems/enrichkit-dadata/spec/fixtures/openapi.json"))
  end
end

task default: %i[spec rubocop]
