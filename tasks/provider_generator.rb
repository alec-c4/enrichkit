# frozen_string_literal: true

require "erb"
require "fileutils"

# Renders templates/provider/ into gems/enrichkit-<name>. It never overwrites
# an existing package, never edits the Gemfile and never publishes anything.
class ProviderGenerator
  class Error < StandardError; end

  NAME_PATTERN = /\A[a-z][a-z0-9_]*\z/

  attr_reader :name

  def initialize(name, root:, templates:, out: $stdout, author: nil, core_version: nil)
    raise Error, "Provider name must match #{NAME_PATTERN.inspect}, e.g. melissa or google_places" unless NAME_PATTERN.match?(name.to_s)

    @name = name.to_s
    @root = root
    @templates = templates
    @out = out
    @author = author || "EnrichKit contributors"
    @core_version = core_version || default_core_version
  end

  def gem_name = "enrichkit-#{name}"

  def class_name = name.split("_").map(&:capitalize).join

  def env_prefix = name.upcase

  attr_reader :core_version

  attr_reader :author

  def year = Time.now.year

  def run
    target = File.join(@root, "gems", gem_name)
    raise Error, "#{target} already exists; refusing to overwrite it" if File.exist?(target)

    template_files.each do |template|
      destination = File.join(target, output_path(template))
      FileUtils.mkdir_p(File.dirname(destination))
      File.write(destination, ERB.new(File.read(template), trim_mode: "-").result(binding))
      @out.puts "create gems/#{gem_name}/#{output_path(template)}"
    end
    @out.puts instructions
    target
  end

  private

  def template_files
    Dir.glob("**/*.erb", File::FNM_DOTMATCH, base: @templates).sort.map { |path| File.join(@templates, path) }
  end

  def output_path(template)
    relative = template.delete_prefix("#{@templates}/").delete_suffix(".erb")
    relative = relative.gsub("__gem_name__", gem_name).gsub("__name__", name)
    relative.sub(/(\A|\/)dot_/, "\\1.")
  end

  def default_core_version
    require_relative "../gems/enrichkit/lib/enrichkit/version"
    EnrichKit::VERSION
  end

  def instructions
    <<~TEXT

      Next steps (see docs/providers.md):
        1. Add to the root Gemfile for local development:
             gem "#{gem_name}", path: "gems/#{gem_name}", require: false
        2. bundle install
        3. Declare capabilities and implement operations test-first.
        4. cd gems/#{gem_name} && bundle exec rspec
    TEXT
  end
end
