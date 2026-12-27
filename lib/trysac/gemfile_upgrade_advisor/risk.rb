# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # Risk scoring: a number from 0 to 100 with its parts listed.
    module Risk
      # Version jump kinds, from the smallest to the largest.
      KINDS = %w[patch minor major].freeze
      # The points of every part of a risk score; the single place where the weights are defined.
      WEIGHTS = {
        "patch" => 5,
        "minor" => 20,
        "major" => 50,
        "direct" => 10,
        "many dependents" => 20,
        "changelog notes" => 10
      }.freeze
      # Number of dependents from which a gem counts as having many dependents.
      MANY_DEPENDENTS = 3
      # Highest possible score.
      MAX_SCORE = 100

      # One weighted part of a score.
      Part = Data.define(:label, :points) do
        # @return [String] for example "major +50"
        def to_s
          "#{label} +#{points}"
        end
      end

      # A score with its parts.
      Assessment = Data.define(:score, :parts)

      # Scores one step.
      #
      # @param kind [String] "patch", "minor" or "major"
      # @param direct [Boolean] whether a gem is a direct dependency of the Gemfile
      # @param dependents [Integer] the largest number of locked gems depending on a gem of the step
      # @param notes [Boolean] whether the changelog has lines about breaking, removed or deprecated
      # @return [Assessment] the score (0 to 100) and its parts
      # @raise [Error] when the kind is unknown
      def self.assess(kind:, direct:, dependents:, notes:)
        raise Error, "unknown kind: #{kind}" unless KINDS.include?(kind)

        labels = [kind]
        labels << "direct" if direct
        labels << "many dependents" if dependents >= MANY_DEPENDENTS
        labels << "changelog notes" if notes
        parts = labels.map { |label| Part.new(label:, points: WEIGHTS.fetch(label)) }
        Assessment.new(score: [parts.sum(&:points), MAX_SCORE].min, parts: parts.freeze)
      end
    end
  end
end
