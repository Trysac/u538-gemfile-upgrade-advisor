# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # Base class of every error raised by this library; it carries a stable machine-readable {#code}.
    class Error < ArgumentError
      # Code of the base error.
      CODE = "error"
      # Longest message kept, so an error never echoes more than a short excerpt of its input.
      MAX_MESSAGE = 200

      # @param message [String, nil] the message, cut to {MAX_MESSAGE} characters
      def initialize(message = nil)
        super(message.nil? ? nil : message.to_s[0, MAX_MESSAGE])
      end

      # @return [String] the stable machine-readable code of this error class
      def code
        self.class::CODE
      end
    end

    # Raised when a lock file is unreadable, too large, not UTF-8, has merge conflict marks or cannot be parsed.
    class InvalidLockfile < Error
      # Code of this error.
      CODE = "invalid_lockfile"

      # @return [Integer, nil] the 1-based line number of the problem, when known
      attr_reader :line

      # @param message [String] the message
      # @param line [Integer, nil] the 1-based line number of the problem
      def initialize(message = "invalid lockfile", line: nil)
        super(message)
        @line = line
      end
    end

    # Raised when a version catalogue is unreadable, too large or does not follow the documented format.
    class InvalidCatalogue < Error
      # Code of this error.
      CODE = "invalid_catalogue"
    end
  end
end
