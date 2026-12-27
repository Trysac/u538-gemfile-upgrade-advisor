# frozen_string_literal: true

require "open3"
require "rbconfig"
require "tmpdir"
require_relative "../../support/builders"

RSpec.describe "a gem missing from the catalogue file" do
  include Builders

  let(:lib) { File.expand_path("../../../lib", __dir__) }
  let(:script) do
    <<~RUBY
      require "trysac/gemfile_upgrade_advisor"
      print Trysac::GemfileUpgradeAdvisor::UpgradeAdvisor.plan_files("Gemfile.lock", "catalogue.json").to_markdown
      network = $LOADED_FEATURES.grep(%r{/(net/|socket|open-uri)})
      abort("network library loaded: \#{network.join(', ')}") unless network.empty?
    RUBY
  end

  # Runs the gem in its own Ruby process on real files: { "rack" => "3.0.9" } is the catalogue.
  def run_on_files(gems, available)
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "Gemfile.lock"), lockfile(gems))
      data = available.transform_values { |version| { "available" => version } }
      File.write(File.join(dir, "catalogue.json"), JSON.generate("gems" => data))
      Open3.capture3(RbConfig.ruby, "-I", lib, "-e", script, chdir: dir)
    end
  end

  it "is reported as no data for foo, without loading a network library" do
    out, err, status = run_on_files([["foo", "1.0.0"], ["rack", "3.0.1"]], { "rack" => "3.0.9" })
    expect(status.exitstatus).to eq(0), err
    expect(out).to include("no data for foo")
    expect(out).not_to include("no data for rack")
  end

  it "is not reported when the catalogue has every gem" do
    out, err, status = run_on_files([["foo", "1.0.0"]], { "foo" => "1.0.1" })
    expect(status.exitstatus).to eq(0), err
    expect(out).not_to include("no data for")
  end
end
