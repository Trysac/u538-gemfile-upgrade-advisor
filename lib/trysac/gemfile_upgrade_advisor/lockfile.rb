# frozen_string_literal: true

require "bundler"

module Trysac
  module GemfileUpgradeAdvisor
    # Reads a Gemfile.lock with Bundler's own parser.
    module Lockfile
      # Largest lock file accepted, in bytes.
      MAX_BYTES = 5 * 1024 * 1024
      # A merge conflict mark at the start of a line.
      CONFLICT_MARK = /\A(?:<{7}|>{7})(?:\s|\z)|\A={7}\s*\z/
      # A section every useful lock file has.
      SECTION = /^(?:GEM|GIT|PATH|DEPENDENCIES)\s*$/

      # A dependency of a locked gem.
      Dep = Data.define(:name, :requirement)
      # A locked gem; kind is :rubygems, :git or :path.
      Locked = Data.define(:name, :version, :kind, :dependencies)
      # The parsed lock file: locked gems and the names of the direct dependencies.
      Lock = Data.define(:specs, :direct)

      # @param content [String] the text of a Gemfile.lock
      # @return [Lock] the locked gems
      # @raise [InvalidLockfile] when the text is not a usable lock file
      def self.parse(content)
        validate(content)
        parser = Bundler::LockfileParser.new(content)
        specs = parser.specs.uniq(&:name).map { |spec| locked(spec) }
        Lock.new(specs: specs.freeze, direct: parser.dependencies.keys.map(&:to_s).freeze)
      rescue Bundler::BundlerError
        raise InvalidLockfile, "lockfile cannot be parsed"
      end

      # @param content [Object] the candidate text
      # @return [void]
      def self.validate(content)
        raise InvalidLockfile, "lockfile must be a String" unless content.is_a?(String)
        raise InvalidLockfile, "lockfile is larger than #{MAX_BYTES} bytes" if content.bytesize > MAX_BYTES
        raise InvalidLockfile, "lockfile is not valid UTF-8" unless content.valid_encoding?

        check_conflicts(content)
        raise InvalidLockfile, "no GEM, GIT, PATH or DEPENDENCIES section" unless content.match?(SECTION)
      end
      private_class_method :validate

      # @param content [String] the text
      # @return [void]
      def self.check_conflicts(content)
        content.each_line.with_index(1) do |line, number|
          next unless CONFLICT_MARK.match?(line)

          raise InvalidLockfile.new("merge conflict mark at line #{number}", line: number)
        end
      end
      private_class_method :check_conflicts

      # @param spec [Object] a Bundler lazy specification
      # @return [Locked] the locked gem
      def self.locked(spec)
        dependencies = spec.dependencies.map { |dep| Dep.new(name: dep.name, requirement: dep.requirement) }
        Locked.new(name: spec.name, version: spec.version, kind: kind(spec.source), dependencies: dependencies.freeze)
      end
      private_class_method :locked

      # @param source [Object] a Bundler source
      # @return [Symbol] :git, :path or :rubygems
      def self.kind(source)
        names = source.class.ancestors.map(&:name)
        return :git if names.include?("Bundler::Source::Git")
        return :path if names.include?("Bundler::Source::Path")

        :rubygems
      end
      private_class_method :kind
    end
  end
end
