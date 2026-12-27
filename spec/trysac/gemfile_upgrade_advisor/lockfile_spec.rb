# frozen_string_literal: true

require "trysac/gemfile_upgrade_advisor"

require_relative "../../support/builders"

RSpec.describe Trysac::GemfileUpgradeAdvisor::Lockfile do
  include Builders

  let(:invalid) { Trysac::GemfileUpgradeAdvisor::InvalidLockfile }

  let(:lock) { described_class.parse(lockfile([["a", "1.0.0", "b (>= 1)"], ["b", "2.0.0"]])) }

  it "reads gem names and versions" do
    expect(lock.specs.map(&:name)).to eq(%w[a b])
    expect(lock.specs.first.version).to eq(Gem::Version.new("1.0.0"))
  end

  it "reads the dependencies of a gem" do
    dep = lock.specs.first.dependencies.first
    expect(dep.name).to eq("b")
    expect(dep.requirement.to_s).to eq(">= 1")
  end

  it "reads the direct dependencies" do
    expect(lock.direct).to eq(%w[a b])
  end

  it "tells git and path gems from registry gems" do
    lock = described_class.parse(lockfile([["a", "1.0.0"]], git: [["g", "1.0.0"]], path: [["p", "1.0.0"]]))
    expect(lock.specs.to_h { |spec| [spec.name, spec.kind] }).to eq("a" => :rubygems, "g" => :git, "p" => :path)
  end

  it "rejects text that is not a String" do
    expect { described_class.parse(nil) }.to raise_error(invalid, /String/)
  end

  it "rejects a lock file that is too large" do
    stub_const("Trysac::GemfileUpgradeAdvisor::Lockfile::MAX_BYTES", 5)
    expect { described_class.parse("GEM\n  specs:\n") }.to raise_error(invalid, /larger/)
  end

  it "rejects invalid UTF-8" do
    expect { described_class.parse("GEM\n\xFF\n") }.to raise_error(invalid, /UTF-8/)
  end

  it "rejects text without a section" do
    expect { described_class.parse("hello") }.to raise_error(invalid, /section/)
  end

  ["<<<<<<< HEAD\n", "=======\r\n", ">>>>>>> feature\n"].each do |mark|
    it "reports the line of the conflict mark #{mark.inspect}" do
      text = "GEM\n  specs:\n#{mark}"
      expect { described_class.parse(text) }.to raise_error(invalid) { |error| expect(error.line).to eq(3) }
    end
  end

  it "does not take indented or longer equals runs for conflict marks" do
    expect { described_class.parse("GEM\n  specs:\n  ========\n") }
      .to raise_error(invalid) { |error| expect(error.message).not_to include("merge conflict") }
  end

  it "keeps the error message short" do
    error = Trysac::GemfileUpgradeAdvisor::Error.new("x" * 500)
    expect(error.message.size).to eq(200)
    expect(error.code).to eq("error")
  end
end
