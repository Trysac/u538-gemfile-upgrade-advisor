# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # Builds a {Plan} from a parsed lock file and a catalogue. One instance builds one plan.
    class Planner
      # A gem with a newer available version.
      Candidate = Data.define(:spec, :available)

      # @param lock [Lockfile::Lock] the parsed lock file
      # @param catalogue [Catalogue] the version catalogue
      def initialize(lock, catalogue)
        @lock = lock
        @catalogue = catalogue
        @candidates = {}
        @dependents = count_dependents(lock.specs)
      end

      # @return [Plan] the plan, sorted by risk and then by name
      def call
        registry, skipped = @lock.specs.partition { |spec| spec.kind == :rubygems }
        no_data = collect_candidates(registry)
        steps, blocked = plan_components
        build_plan(steps, blocked, skipped, no_data)
      end

      private

      def build_plan(steps, blocked, skipped, no_data)
        Plan.new(
          steps: steps.sort_by { |step| [step.risk, step.names.first] }.freeze,
          blocked: blocked.sort.freeze,
          not_analysed: not_analysed(skipped),
          no_data: no_data.sort.freeze
        )
      end

      def not_analysed(skipped)
        skipped.map { |spec| NotAnalysed.new(name: spec.name, reason: "#{spec.kind} source") }
               .sort_by(&:name).freeze
      end

      def count_dependents(specs)
        specs.each_with_object(Hash.new(0)) do |spec, counts|
          spec.dependencies.map(&:name).uniq.each { |name| counts[name] += 1 unless name == spec.name }
        end
      end

      def collect_candidates(specs)
        specs.filter_map do |spec|
          entry = @catalogue.entry(spec.name)
          next "no data for #{spec.name}" if entry.nil?

          @candidates[spec.name] = Candidate.new(spec:, available: entry.available) if entry.available > spec.version
          nil
        end
      end

      def plan_components
        components = Groups.components(@candidates.keys, @lock.specs)
        index = component_index(components)
        components.each_with_object([[], []]) do |names, (steps, blocked)|
          reasons = component_blockers(names, index)
          if reasons.empty?
            steps << build_step(names)
          else
            blocked.concat(blocked_lines(names, reasons))
          end
        end
      end

      def component_index(components)
        components.each_with_index.flat_map { |names, i| names.map { |name| [name, i] } }.to_h
      end

      def component_blockers(names, index)
        names.to_h { |name| [name, blockers(name, index)] }.reject { |_name, list| list.empty? }
      end

      def blockers(name, index)
        available = @candidates.fetch(name).available
        @lock.specs.flat_map do |other|
          next [] if index[other.name] == index[name]

          held_dependencies(other, name, available).map do |dep|
            "#{name} #{available} blocked by #{other.name} #{other.version} (#{dep.name} #{dep.requirement})"
          end
        end
      end

      def held_dependencies(spec, name, available)
        spec.dependencies.select { |dep| dep.name == name && !dep.requirement.satisfied_by?(available) }
      end

      def blocked_lines(names, reasons)
        lines = reasons.values.flatten
        holder = reasons.keys.first
        (names - reasons.keys).each do |name|
          lines << "#{name} #{@candidates[name].available} held back with #{holder} (moves together)"
        end
        lines
      end

      def build_step(names)
        changes = names.map { |name| change(name) }
        kind = highest_kind(changes)
        assessment = Risk.assess(kind:, **risk_inputs(names, changes))
        Step.new(names:, changes:, kind:, risk: assessment.score, parts: assessment.parts)
      end

      def risk_inputs(names, changes)
        { direct: names.any? { |name| @lock.direct.include?(name) },
          dependents: names.map { |name| @dependents[name] }.max,
          notes: changes.any? { |each| each.notes && !each.notes.empty? } }
      end

      def highest_kind(changes)
        changes.map(&:kind).max_by { |each_kind| Risk::KINDS.index(each_kind) }
      end

      def change(name)
        candidate = @candidates.fetch(name)
        from = candidate.spec.version
        to = candidate.available
        text = @catalogue.changelog(name)
        Change.new(name:, from:, to:, kind: VersionJump.classify(from, to),
                   notes: text && Changelog.notes(text, from, to))
      end
    end
  end
end
