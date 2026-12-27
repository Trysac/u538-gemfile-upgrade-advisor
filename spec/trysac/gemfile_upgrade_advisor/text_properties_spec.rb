# frozen_string_literal: true

require_relative "../../support/builders"

# Property specs: generated inputs from a fixed seed.
RSpec.describe "upgrade plan properties" do
  include Builders

  def random_version(rng)
    "#{rng.rand(0..2)}.#{rng.rand(0..3)}.#{rng.rand(0..3)}"
  end

  def naive_kind(from, to)
    old = from.split(".").map(&:to_i)
    new = to.split(".").map(&:to_i)
    if old[0] != new[0] || (old[0].zero? && old[1] != new[1])
      "major"
    elsif old[1] != new[1]
      "minor"
    else
      "patch"
    end
  end

  def random_constraint(rng, version)
    [">= 0", "= #{version}", "< 2"].sample(random: rng)
  end

  def random_deps(rng, index, versions)
    others = (0...versions.size).to_a.reject { |j| j == index }
    others.sample(rng.rand(0..2), random: rng).map { |j| "g#{j} (#{random_constraint(rng, versions[j])})" }
  end

  def scenario(rng)
    count = rng.rand(1..8)
    versions = Array.new(count) { random_version(rng) }
    gems = versions.each_with_index.map { |version, i| ["g#{i}", version, *random_deps(rng, i, versions)] }
    available = (0...count).to_h { |i| ["g#{i}", random_version(rng)] }.reject { rng.rand(5).zero? }
    [gems, available]
  end

  # Pairs of plans per generated scenario: the original order and a shuffled one.
  def sample_plans
    rng = Random.new(42)
    advisor = Trysac::GemfileUpgradeAdvisor::UpgradeAdvisor
    Array.new(40) do
      gems, available = scenario(rng)
      cat = catalogue(available)
      first = advisor.plan(lockfile(gems), cat)
      second = advisor.plan(lockfile(gems.shuffle(random: rng)), cat)
      [first, second]
    end
  end

  def plan_keys(plan)
    plan.steps.map { |step| [step.risk, step.names.first] }
  end

  it "classifies like a naive implementation" do
    rng = Random.new(20_240_607)
    300.times do
      from = random_version(rng)
      to = random_version(rng)
      jump = Trysac::GemfileUpgradeAdvisor::VersionJump.classify(Gem::Version.new(from), Gem::Version.new(to))
      expect(jump).to eq(naive_kind(from, to))
    end
  end

  it "gives identical bytes whatever the input order" do
    same = sample_plans.map { |first, second| first.to_markdown.bytes == second.to_markdown.bytes }
    expect(same).to all(be(true))
  end

  it "sorts the steps by risk and name" do
    expect(sample_plans.map { |first, _| plan_keys(first) }).to all(satisfy { |keys| keys == keys.sort })
  end

  it "keeps every risk between 0 and 100" do
    risks = sample_plans.flat_map { |first, _| first.steps.map(&:risk) }
    expect(risks).to all(be_between(0, 100))
  end

  it "sorts the names of each step" do
    names = sample_plans.flat_map { |first, _| first.steps.map(&:names) }
    expect(names).to all(satisfy { |list| list == list.sort })
  end

  it "caps each risk at the sum of its parts" do
    pairs = sample_plans.flat_map do |first, _|
      first.steps.map { |step| [step.risk, [step.parts.sum(&:points), 100].min] }
    end
    expect(pairs).to all(satisfy { |pair| pair[0] == pair[1] })
  end
end
