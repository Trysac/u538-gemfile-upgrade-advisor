# frozen_string_literal: true

require "trysac/gemfile_upgrade_advisor"

require "tmpdir"
require_relative "../../support/builders"

RSpec.describe Trysac::GemfileUpgradeAdvisor::Catalogue do
  include Builders

  let(:invalid) { Trysac::GemfileUpgradeAdvisor::InvalidCatalogue }

  let(:cat) { described_class.parse('{"gems":{"rack":{"available":"3.0.9"},"alpha":{"available":"1.0"}}}') }

  it "gives entries by name" do
    expect(cat.entry("rack").available).to eq(Gem::Version.new("3.0.9"))
    expect(cat.entry("foo")).to be_nil
  end

  it "lists names and size" do
    expect(cat.names).to eq(%w[alpha rack])
    expect(cat.size).to eq(2)
  end

  it "gives no changelog without one" do
    expect(cat.changelog("foo")).to be_nil
    expect(cat.changelog("rack")).to be_nil
  end

  [
    "not json",
    "null",
    "[]",
    '{"gems": []}',
    '{"gems": {"a": 1}}',
    '{"gems": {"a": {}}}',
    '{"gems": {"a": {"available": "x.y"}}}',
    '{"gems": {"a": {"available": 3}}}',
    '{"gems": {"a": {"available": ""}}}',
    '{"gems": {"a": {"available": "1.0", "changelog": "../x"}}}',
    '{"gems": {"a": {"available": "1.0", "changelog": "/etc/passwd"}}}',
    '{"gems": {"a": {"available": "1.0", "changelog": "C:\\\\x"}}}',
    '{"gems": {"a": {"available": "1.0", "changelog": ""}}}',
    '{"gems": {"a": {"available": "1.0", "changelog": 5}}}',
    '{"gems": {"a": {"available": "1.0", "changelog_text": 5}}}'
  ].each do |bad|
    it "rejects #{bad[0, 40].inspect}" do
      expect { described_class.parse(bad) }.to raise_error(invalid) { |error|
        expect(error.code).to eq("invalid_catalogue")
      }
    end
  end

  it "rejects text that is not a String" do
    expect { described_class.parse(5) }.to raise_error(invalid, /String/)
  end

  it "rejects deep nesting" do
    expect { described_class.parse("#{"[" * 20}#{"]" * 20}") }.to raise_error(invalid)
  end

  it "rejects a catalogue that is too large" do
    stub_const("Trysac::GemfileUpgradeAdvisor::Catalogue::MAX_BYTES", 10)
    expect { described_class.parse('{"gems":{}}  ') }.to raise_error(invalid, /larger/)
  end

  it "rejects too many gems" do
    stub_const("Trysac::GemfileUpgradeAdvisor::Catalogue::MAX_GEMS", 1)
    json = '{"gems":{"a":{"available":"1"},"b":{"available":"1"}}}'
    expect { described_class.parse(json) }.to raise_error(invalid, /more than/)
  end

  describe ".load" do
    it "reads a file and its changelog next to it" do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, "log.md"), "## 2.0.0\n- removed it\n")
        File.write(File.join(dir, "catalogue.json"), '{"gems":{"a":{"available":"2.0.0","changelog":"log.md"}}}')
        cat = described_class.load(File.join(dir, "catalogue.json"))
        expect(cat.changelog("a")).to include("removed it")
      end
    end

    it "gives nil for a changelog file that does not exist" do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, "catalogue.json"), '{"gems":{"a":{"available":"2.0.0","changelog":"none.md"}}}')
        expect(described_class.load(File.join(dir, "catalogue.json")).changelog("a")).to be_nil
      end
    end

    def link_out(target, path)
      File.symlink(target, path)
    rescue Errno::EACCES
      skip "creating symbolic links needs privilege on this machine"
    end

    it "does not follow a symbolic link out of the directory" do
      skip "symbolic links are not supported" unless File.respond_to?(:symlink)
      Dir.mktmpdir do |outer|
        Dir.mkdir(File.join(outer, "inside"))
        File.write(File.join(outer, "secret.md"), "secret")
        link_out(File.join(outer, "secret.md"), File.join(outer, "inside", "link.md"))
        File.write(File.join(outer, "inside", "c.json"), '{"gems":{"a":{"available":"2.0.0","changelog":"link.md"}}}')
        expect(described_class.load(File.join(outer, "inside", "c.json")).changelog("a")).to be_nil
      end
    end

    it "does not read a changelog that is too large" do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, "log.md"), "0123456789")
        File.write(File.join(dir, "c.json"), '{"gems":{"a":{"available":"2.0.0","changelog":"log.md"}}}')
        stub_const("Trysac::GemfileUpgradeAdvisor::Catalogue::MAX_CHANGELOG_BYTES", 5)
        expect(described_class.load(File.join(dir, "c.json")).changelog("a")).to be_nil
      end
    end

    it "raises InvalidCatalogue for a missing file" do
      expect { described_class.load("/nonexistent/c.json") }.to raise_error(invalid, /cannot read/)
    end

    it "raises InvalidCatalogue for a file that is too large" do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, "c.json"), '{"gems":{}}')
        stub_const("Trysac::GemfileUpgradeAdvisor::Catalogue::MAX_BYTES", 3)
        expect { described_class.load(File.join(dir, "c.json")) }.to raise_error(invalid, /larger/)
      end
    end
  end
end
