# frozen_string_literal: true

require "rake"
require "fileutils"

ROOT = __dir__

desc "Build all gems into pkg/"
task :build do
  output_dir = File.join(ROOT, "pkg")
  FileUtils.mkdir_p(output_dir)

  Dir.glob(File.join(ROOT, "gems/*/*.gemspec")).sort.each do |path|
    spec = Gem::Specification.load(path)
    abort "Invalid gemspec: #{path}" unless spec

    Dir.chdir(File.dirname(path)) do
      sh "gem", "build", File.basename(path),
         "--output", File.join(output_dir, "#{spec.full_name}.gem")
    end
  end
end
