# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # One gem moving from a locked version to an available one. `notes` is nil when no changelog was found,
    # otherwise the matching lines (possibly none).
    Change = Data.define(:name, :from, :to, :kind, :notes) do
      # @return [Array<String>] Markdown lines describing the change and its changelog notes
      def to_markdown_lines
        ["- #{name} #{from} -> #{to} (#{kind})", *notes_lines.map { |line| "  #{line}" }]
      end

      private

      def notes_lines
        return ["- changelog: not found"] if notes.nil?
        return ["- changelog: no matching lines"] if notes.empty?

        ["- changelog:", *notes.map { |line| "  #{line}" }]
      end
    end

    # A group of gems upgraded together, with its risk. `parts` are {Risk::Part} values.
    Step = Data.define(:names, :changes, :kind, :risk, :parts) do
      # @return [Boolean] whether several gems move together
      def group?
        names.size > 1
      end

      # @param index [Integer] the 1-based position of the step
      # @return [String] the Markdown of the step
      def to_markdown(index)
        [
          "### #{index}. #{names.join(" + ")} (#{kind}, risk #{risk})",
          *changes.flat_map(&:to_markdown_lines),
          "- risk: #{risk} (#{parts.join(", ")})"
        ].join("\n")
      end
    end

    # A gem that is not analysed (git or path source); it has no version in the plan.
    NotAnalysed = Data.define(:name, :reason) do
      # @return [String] for example "foo: not analysed (git source)"
      def to_s
        "#{name}: not analysed (#{reason})"
      end
    end

    # The upgrade plan: steps from the lowest risk to the highest, then the gems that cannot move.
    Plan = Data.define(:steps, :blocked, :not_analysed, :no_data) do
      # @return [String] the plan in Markdown; the same input always gives the same bytes
      def to_markdown
        blocks = ["# Upgrade plan", "## Steps"]
        blocks.concat(step_blocks)
        blocks.concat(list_blocks)
        "#{blocks.join("\n\n")}\n"
      end

      private

      def step_blocks
        return ["No upgrades available."] if steps.empty?

        steps.each_with_index.map { |step, index| step.to_markdown(index + 1) }
      end

      def list_blocks
        { "Blocked" => blocked, "Not analysed" => not_analysed.map(&:to_s), "No data" => no_data }
          .reject { |_title, items| items.empty? }
          .map { |title, items| "## #{title}\n#{items.map { |item| "- #{item}" }.join("\n")}" }
      end
    end
  end
end
