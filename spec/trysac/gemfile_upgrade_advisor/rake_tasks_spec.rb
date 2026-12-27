# frozen_string_literal: true

require "open3"
require "rbconfig"
require "tmpdir"
require "rake"
require_relative "../../support/builders"

RSpec.describe "the upgrade:plan rake task" do
  include Builders

  let(:root) { File.expand_path("../../..", __dir__) }
  let(:tasks) { File.join(root, "lib", "trysac", "gemfile_upgrade_advisor", "rake_tasks.rb") }

  def write_files(dir)
    File.write(File.join(dir, "Gemfile.lock"), lockfile([["rack", "3.0.1"]]))
    File.write(File.join(dir, "catalogue.json"), '{"gems":{"rack":{"available":"3.0.9"}}}')
  end

  def run_separately(dir)
    code = "require 'rake'; Rake.application.run(ARGV)"
    Open3.capture3(
      RbConfig.ruby, "-I", File.join(root, "lib"), "-e", code, "--", "-f", tasks,
      "upgrade:plan[Gemfile.lock,catalogue.json]", chdir: dir
    )
  end

  it "prints the plan in Markdown from a separate process" do
    Dir.mktmpdir do |dir|
      write_files(dir)
      out, err, status = run_separately(dir)
      expect(status.exitstatus).to eq(0), err
      expect(out).to include("patch")
      expect(out).to include("# Upgrade plan")
    end
  end

  describe "in this process" do
    around do |example|
      original = Rake.application
      recording = Rake::TaskManager.record_task_metadata
      Rake::TaskManager.record_task_metadata = true
      Rake.application = Rake::Application.new
      load tasks
      example.run
    ensure
      Rake.application = original
      Rake::TaskManager.record_task_metadata = recording
    end

    it "prints the plan" do
      Dir.mktmpdir do |dir|
        write_files(dir)
        expect { Rake::Task["upgrade:plan"].invoke(File.join(dir, "Gemfile.lock"), File.join(dir, "catalogue.json")) }
          .to output(/patch/).to_stdout
      end
    end

    it "documents the task invocation" do
      expect(Rake::Task["upgrade:plan"].comment).to include("rake upgrade:plan[Gemfile.lock,catalogue.json]")
    end

    it "explains the usage when an argument is missing" do
      expect { Rake::Task["upgrade:plan"].invoke("Gemfile.lock") }.to raise_error(ArgumentError, /usage/)
    end
  end
end
