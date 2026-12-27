# frozen_string_literal: true

require "json"

# Helpers that build lock file text and catalogues for the specs.
module Builders
  module_function

  # gems: [[name, version, "dep (req)", ...], ...]
  def lockfile(gems, direct: nil, git: [], path: [])
    direct ||= gems.map(&:first)
    parts = ["GEM\n  remote: https://rubygems.org/\n  specs:\n#{gem_lines(gems)}"]
    parts.concat(git.map { |name, version| git_section(name, version) })
    parts.concat(path.map { |name, version| path_section(name, version) })
    parts << "PLATFORMS\n  ruby\n"
    parts << "DEPENDENCIES\n#{direct.map { |name| "  #{name}\n" }.join}"
    parts.join("\n")
  end

  def git_section(name, version)
    "GIT\n  remote: https://example.com/#{name}.git\n  " \
      "revision: 0123456789abcdef0123456789abcdef01234567\n  " \
      "specs:\n    #{name} (#{version})\n"
  end

  def path_section(name, version)
    "PATH\n  remote: .\n  specs:\n    #{name} (#{version})\n"
  end

  def gem_lines(gems)
    gems.map do |name, version, *deps|
      "    #{name} (#{version})\n#{deps.map { |dep| "      #{dep}\n" }.join}"
    end.join
  end

  # gems: { "rack" => "3.0.9" } or { "rack" => { "available" => "3.0.9", ... } }
  def catalogue(gems, base_dir: nil)
    data = gems.transform_values { |value| value.is_a?(String) ? { "available" => value } : value }
    Trysac::GemfileUpgradeAdvisor::Catalogue.parse(JSON.generate("gems" => data), base_dir:)
  end
end
