# frozen_string_literal: true

require "trysac/gemfile_upgrade_advisor"

RSpec.describe Trysac::GemfileUpgradeAdvisor::Changelog do
  def v(text)
    Gem::Version.new(text)
  end

  let(:text) do
    <<~MD
      # Changelog

      ## Unreleased
      - Removed the legacy cache

      ## [3.0.9] - 2023-01-02
      ### Removed
      - Removed old API
      - Fixed typo

      ## 3.0.5
      - deprecated thing

      ## 3.0.1
      - Breaking: nothing here
    MD
  end

  it "keeps the matching lines of the versions after the locked one up to the available one" do
    expect(described_class.notes(text, v("3.0.1"), v("3.0.9")))
      .to eq(["### Removed", "- Removed old API", "- deprecated thing"])
  end

  it "matches the word breaking" do
    log = "## 2.0.0\n- breaking change\n"
    expect(described_class.notes(log, v("1.0.0"), v("2.0.0"))).to eq(["- breaking change"])
  end

  it "gives nothing when no version is in range" do
    expect(described_class.notes(text, v("3.0.9"), v("4.0.0"))).to eq([])
  end

  it "ignores a text without version headings" do
    expect(described_class.notes("- removed everything\n", v("1.0"), v("2.0"))).to eq([])
  end

  it "caps the number of lines" do
    many = "## 1.0.1\n#{"- removed x\n" * 30}"
    expect(described_class.notes(many, v("1.0.0"), v("1.0.1")).size).to eq(described_class::MAX_LINES)
  end

  it "caps the length of a line and drops control characters" do
    long = "## 1.0.1\n- removed #{"x" * 500}\n- removed\u0007x\n"
    lines = described_class.notes(long, v("1.0.0"), v("1.0.1"))
    expect(lines.first.size).to eq(described_class::MAX_LINE)
    expect(lines.last).to eq("- removed x")
  end
end
