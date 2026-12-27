# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # Classifies the distance between two versions.
    module VersionJump
      # Classifies an upgrade as "patch", "minor" or "major". Below 1.0 a change of the minor number is "major".
      #
      # @param from [Gem::Version] the locked version
      # @param to [Gem::Version] the available version
      # @return [String] "patch", "minor" or "major"
      def self.classify(from, to)
        old = segments(from)
        new = segments(to)
        return "major" if old[0] != new[0]
        return "major" if old[0].zero? && old[1] != new[1]
        return "minor" if old[1] != new[1]

        "patch"
      end

      # @param version [Gem::Version] a version
      # @return [Array<Integer>] its first two numeric segments, padded with zeros
      def self.segments(version)
        numbers = version.segments.first(2).map { |segment| segment.is_a?(Integer) ? segment : 0 }
        (numbers + [0, 0]).first(2)
      end
      private_class_method :segments
    end
  end
end
