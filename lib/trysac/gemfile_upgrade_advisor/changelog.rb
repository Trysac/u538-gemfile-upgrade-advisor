# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # Extracts the interesting lines between two versions from a changelog text.
    module Changelog
      # Most lines returned.
      MAX_LINES = 20
      # Longest line returned.
      MAX_LINE = 200
      # Lines of interest.
      KEYWORDS = /breaking|removed|deprecated/i
      # A Markdown heading.
      HEADING = /\A(\#{1,6})\s+(.*)\z/
      # A version at the start of a heading text.
      VERSION_TOKEN = /\A\[?v?(\d+(?:\.\d+)*(?:[.-][0-9A-Za-z]+)*)\]?/

      # @param text [String] the changelog
      # @param from [Gem::Version] the locked version (excluded)
      # @param to [Gem::Version] the available version (included)
      # @return [Array<String>] the lines of the versions in the range that match breaking, removed or deprecated
      def self.notes(text, from, to)
        state = nil
        found = []
        text.each_line do |raw|
          line = raw.strip
          state = track(state, line)
          next unless wanted?(state, line, from, to)

          found << line.gsub(/[[:cntrl:]]/, " ")[0, MAX_LINE]
          break if found.size >= MAX_LINES
        end
        found
      end

      # @param state [Array, nil] the current version and heading level
      # @param line [String] a stripped line of the changelog
      # @return [Array, nil] the state after the line
      def self.track(state, line)
        heading = HEADING.match(line)
        heading ? next_state(heading, state) : state
      end
      private_class_method :track

      # @return [Boolean] whether the line lies in the version range and matches a keyword
      def self.wanted?(state, line, from, to)
        state && state.first > from && state.first <= to && KEYWORDS.match?(line)
      end
      private_class_method :wanted?

      # @param heading [MatchData] a heading match
      # @param state [Array, nil] the current version and heading level
      # @return [Array, nil] the new state
      def self.next_state(heading, state)
        level = heading[1].size
        token = VERSION_TOKEN.match(heading[2])
        if token && Gem::Version.correct?(token[1])
          [Gem::Version.new(token[1]), level]
        elsif state && level <= state.last
          nil
        else
          state
        end
      end
      private_class_method :next_state
    end
  end
end
