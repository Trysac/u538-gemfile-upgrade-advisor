# frozen_string_literal: true

require "trysac/gemfile_upgrade_advisor"

require "tmpdir"
require_relative "../../support/builders"

RSpec.describe Trysac::GemfileUpgradeAdvisor::UpgradeAdvisor do
  include Builders

  def plan_for(gems, available, **)
    described_class.plan(lockfile(gems, **), catalogue(available))
  end

  describe "version jumps" do
    { "3.0.9" => "patch", "3.1.0" => "minor", "4.0.0" => "major" }.each do |available, kind|
      it "reports rack 3.0.1 -> #{available} as #{kind}" do
        plan = plan_for([["rack", "3.0.1"]], { "rack" => available })
        expect(plan.steps.map(&:kind)).to eq([kind])
      end
    end

    it "treats a change from 0.4.2 to 0.5.0 as major" do
      plan = plan_for([["thing", "0.4.2"]], { "thing" => "0.5.0" })
      expect(plan.steps.first.kind).to eq("major")
    end

    it "keeps 0.4.2 to 0.4.9 a patch" do
      plan = plan_for([["thing", "0.4.2"]], { "thing" => "0.4.9" })
      expect(plan.steps.first.kind).to eq("patch")
    end

    it "has no step when everything is up to date" do
      plan = plan_for([["rack", "3.0.1"]], { "rack" => "3.0.1" })
      expect(plan.steps).to be_empty
      expect(plan.to_markdown).to include("No upgrades available.")
    end
  end

  describe "blocked gems" do
    let(:held_plan) do
      plan_for([["alpha", "3.0.0"], ["beta", "3.2.0", "alpha (< 4)"]], { "alpha" => "4.0.0", "beta" => "3.2.0" })
    end

    it "reports a gem held back by another with the reason" do
      expect(held_plan.blocked).to eq(["alpha 4.0.0 blocked by beta 3.2.0 (alpha < 4)"])
      expect(held_plan.blocked.first).to include("alpha 4.0.0 blocked by beta 3.2.0")
    end

    it "leaves the held-back gem out of the steps" do
      expect(held_plan.steps).to be_empty
      expect(held_plan.to_markdown).to include("## Blocked")
    end

    it "holds back the members of a group together" do
      gems = [["x", "1.0.0"], ["y", "1.0.0", "x (= 1.0.0)"], ["z", "1.0.0", "y (< 1.5)"]]
      plan = plan_for(gems, { "x" => "1.0.1", "y" => "2.0.0" })
      expect(plan.blocked).to include("x 1.0.1 held back with y (moves together)")
      expect(plan.steps).to be_empty
    end
  end

  describe "groups" do
    let(:group_plan) do
      gems = [["rspec-core", "3.12.0"], ["rspec-expectations", "3.12.0", "rspec-core (= 3.12.0)"]]
      plan_for(gems, { "rspec-core" => "3.12.1", "rspec-expectations" => "3.12.1" })
    end

    it "puts gems joined by an exact constraint in the same step" do
      expect(group_plan.steps.size).to eq(1)
      expect(group_plan.steps.first.names).to eq(%w[rspec-core rspec-expectations])
    end

    it "marks and shows the joined step as a group" do
      expect(group_plan.steps.first).to be_group
      expect(group_plan.to_markdown).to include("rspec-core + rspec-expectations")
    end
  end

  describe "risk" do
    let(:gems) do
      [["core", "1.0.0"], ["a", "1.0.0", "core (>= 0)"], ["b", "1.0.0", "core (>= 0)"], ["c", "1.0.0", "core (>= 0)"]]
    end
    let(:available) { { "core" => "2.0.0", "a" => "1.0.0", "b" => "1.0.0", "c" => "1.0.0" } }

    it "lists the parts of the score" do
      plan = plan_for(gems, available, direct: ["core"])
      step = plan.steps.first
      expect(step.parts.map(&:to_s)).to eq(["major +50", "direct +10", "many dependents +20"])
      expect(step.risk).to eq(80)
      expect(plan.to_markdown).to include("major +50, direct +10, many dependents +20")
    end

    it "adds the changelog notes to the score" do
      text = "## 3.0.9\n- Removed old API\n- Fixed typo\n## 3.0.1\n- deprecated thing\n"
      cat = catalogue({ "rack" => { "available" => "3.0.9", "changelog_text" => text } })
      step = described_class.plan(lockfile([["rack", "3.0.1"]]), cat).steps.first
      expect(step.parts.map(&:to_s)).to eq(["patch +5", "direct +10", "changelog notes +10"])
    end
  end

  describe "ordering" do
    it "goes from the lowest risk to the highest" do
      plan = plan_for([["aaa", "1.0.0"], ["zzz", "1.0.0"]], { "aaa" => "1.1.0", "zzz" => "1.0.1" })
      expect(plan.steps.map { |step| step.names.first }).to eq(%w[zzz aaa])
    end

    it "orders equal risk by name and gives identical bytes twice" do
      gems = [["beta", "1.0.0"], ["alpha", "1.0.0"]]
      available = { "alpha" => "1.0.1", "beta" => "1.0.1" }
      first = plan_for(gems, available)
      second = plan_for(gems.reverse, available)
      expect(first.steps.map { |step| step.names.first }).to eq(%w[alpha beta])
      expect(first.to_markdown.bytes).to eq(second.to_markdown.bytes)
    end
  end

  describe "git and path gems" do
    let(:source_plan) do
      lock = lockfile([["rack", "3.0.1"]], git: [["foo", "1.2.3"]], path: [["mylib", "0.0.7"]])
      described_class.plan(lock, catalogue({ "rack" => "3.0.9", "foo" => "9.9.9" }))
    end

    it "lists them as not analysed without a version" do
      expect(source_plan.not_analysed.map(&:to_s)).to eq(["foo: not analysed (git source)",
                                                          "mylib: not analysed (path source)"])
    end

    it "marks them as not analysed in the report" do
      expect(source_plan.to_markdown).to include("not analysed")
      expect(source_plan.to_markdown).not_to include("1.2.3")
    end

    it "hides the catalogue and path versions in the report" do
      expect(source_plan.to_markdown).not_to include("9.9.9")
      expect(source_plan.to_markdown).not_to include("0.0.7")
    end
  end

  describe "changelog" do
    it "says changelog: not found without a changelog" do
      plan = plan_for([["rack", "3.0.1"]], { "rack" => "3.0.9" })
      expect(plan.steps.first.changes.first.notes).to be_nil
      expect(plan.to_markdown).to include("changelog: not found")
    end

    it "gives the lines between both versions" do
      text = "## 3.0.9\n- Removed old API\n- Fixed typo\n## 3.0.1\n- deprecated thing\n"
      cat = catalogue({ "rack" => { "available" => "3.0.9", "changelog_text" => text } })
      plan = described_class.plan(lockfile([["rack", "3.0.1"]]), cat)
      expect(plan.steps.first.changes.first.notes).to eq(["- Removed old API"])
      expect(plan.to_markdown).to include("- Removed old API")
    end

    it "says when no line matches" do
      cat = catalogue({ "rack" => { "available" => "3.0.9", "changelog_text" => "## 3.0.9\n- Fixed typo\n" } })
      plan = described_class.plan(lockfile([["rack", "3.0.1"]]), cat)
      expect(plan.to_markdown).to include("changelog: no matching lines")
    end

    it "reads a local changelog file" do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, "CHANGELOG.md"), "## 3.0.9\n- Deprecated the old way\n")
        cat = catalogue({ "rack" => { "available" => "3.0.9", "changelog" => "CHANGELOG.md" } }, base_dir: dir)
        plan = described_class.plan(lockfile([["rack", "3.0.1"]]), cat)
        expect(plan.steps.first.changes.first.notes).to eq(["- Deprecated the old way"])
      end
    end
  end

  describe "catalogue" do
    it "says no data for a gem missing from the catalogue" do
      plan = plan_for([["foo", "1.0.0"]], {})
      expect(plan.no_data).to eq(["no data for foo"])
      expect(plan.to_markdown).to include("no data for foo")
    end

    it "rejects something that is not a Catalogue" do
      expect { described_class.plan(lockfile([["rack", "3.0.1"]]), {}) }
        .to raise_error(described_class::InvalidCatalogue) { |error| expect(error.code).to eq("invalid_catalogue") }
    end
  end

  describe "lock file errors" do
    def conflict_plan
      lines = lockfile([["rack", "3.0.1"], ["rake", "13.0.0"]]).lines
      lines.insert(11, "<<<<<<< HEAD\n")
      described_class.plan(lines.join, catalogue({}))
    end

    def conflict_error
      conflict_plan
      nil
    rescue described_class::InvalidLockfile => e
      e
    end

    it "raises InvalidLockfile with the line of a merge conflict mark" do
      expect { conflict_plan }.to raise_error(described_class::InvalidLockfile, /12/)
    end

    it "gives the line of the merge conflict mark" do
      expect(conflict_error.line).to eq(12)
    end

    it "gives the invalid_lockfile code" do
      expect(conflict_error.code).to eq("invalid_lockfile")
    end
  end

  describe ".plan_files" do
    it "reads both files" do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, "Gemfile.lock"), lockfile([["rack", "3.0.1"]]))
        File.write(File.join(dir, "catalogue.json"), JSON.generate("gems" => { "rack" => { "available" => "3.1.0" } }))
        plan = described_class.plan_files(File.join(dir, "Gemfile.lock"), File.join(dir, "catalogue.json"))
        expect(plan.steps.first.kind).to eq("minor")
      end
    end

    it "raises InvalidLockfile for a missing lock file" do
      expect { described_class.plan_files("/nonexistent/Gemfile.lock", "x.json") }
        .to raise_error(described_class::InvalidLockfile, /cannot read/)
    end

    it "raises InvalidLockfile for a too large lock file" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "Gemfile.lock")
        File.write(path, "GEM\n")
        stub_const("Trysac::GemfileUpgradeAdvisor::Lockfile::MAX_BYTES", 2)
        expect { described_class.plan_files(path, "x.json") }.to raise_error(described_class::InvalidLockfile, /larger/)
      end
    end

    it "raises InvalidCatalogue for a missing catalogue" do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, "Gemfile.lock"), lockfile([["rack", "3.0.1"]]))
        expect { described_class.plan_files(File.join(dir, "Gemfile.lock"), File.join(dir, "none.json")) }
          .to raise_error(described_class::InvalidCatalogue, /cannot read/)
      end
    end
  end

  describe "public constants" do
    it "exposes the plan and step classes" do
      expect(described_class::Plan).to be(Trysac::GemfileUpgradeAdvisor::Plan)
      expect(described_class::Step).to be(Trysac::GemfileUpgradeAdvisor::Step)
    end

    it "exposes the catalogue and lock file error classes" do
      expect(described_class::Catalogue).to be(Trysac::GemfileUpgradeAdvisor::Catalogue)
      expect(described_class::InvalidLockfile).to be(Trysac::GemfileUpgradeAdvisor::InvalidLockfile)
    end
  end
end
