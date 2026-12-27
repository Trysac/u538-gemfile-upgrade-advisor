# frozen_string_literal: true

RSpec.describe "risk, version jumps and groups" do
  let(:risk) { Trysac::GemfileUpgradeAdvisor::Risk }
  let(:jump) { Trysac::GemfileUpgradeAdvisor::VersionJump }

  it "documents the weights in one constant" do
    expect(risk::WEIGHTS).to eq(
      "patch" => 5, "minor" => 20, "major" => 50, "direct" => 10, "many dependents" => 20, "changelog notes" => 10
    )
  end

  it "caps the score at 100" do
    stub_const("Trysac::GemfileUpgradeAdvisor::Risk::WEIGHTS", risk::WEIGHTS.merge("major" => 99))
    result = risk.assess(kind: "major", direct: true, dependents: 9, notes: true)
    expect(result.score).to eq(100)
  end

  it "rejects an unknown kind" do
    expect { risk.assess(kind: "huge", direct: false, dependents: 0, notes: false) }
      .to raise_error(Trysac::GemfileUpgradeAdvisor::Error, /unknown kind/)
  end

  it "does not count few dependents" do
    result = risk.assess(kind: "minor", direct: false, dependents: 2, notes: false)
    expect(result.parts.map(&:to_s)).to eq(["minor +20"])
  end

  it "classifies a version with a pre-release or one segment" do
    expect(jump.classify(Gem::Version.new("1"), Gem::Version.new("2.0.0.pre"))).to eq("major")
    expect(jump.classify(Gem::Version.new("1.0.0"), Gem::Version.new("1.0.0.1"))).to eq("patch")
  end

  it "groups only exact constraints" do
    dep = Trysac::GemfileUpgradeAdvisor::Lockfile::Dep
    locked = Trysac::GemfileUpgradeAdvisor::Lockfile::Locked
    version = Gem::Version.new("1.0.0")
    specs = [
      locked.new(name: "a", version:, kind: :rubygems,
                 dependencies: [dep.new(name: "b", requirement: Gem::Requirement.new("= 1.0.0"))]),
      locked.new(name: "c", version:, kind: :rubygems,
                 dependencies: [dep.new(name: "a", requirement: Gem::Requirement.new("~> 1.0"))])
    ]
    expect(Trysac::GemfileUpgradeAdvisor::Groups.components(%w[a b c], specs)).to eq([%w[a b], ["c"]])
  end
end
