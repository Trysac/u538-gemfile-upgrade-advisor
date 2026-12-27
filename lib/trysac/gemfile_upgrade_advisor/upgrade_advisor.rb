# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # Public entry point: reads a lock file and a local version catalogue and builds an upgrade plan.
    # It never changes the Gemfile, never runs bundler and never calls the network.
    module UpgradeAdvisor
      # The plan class returned by {.plan}.
      Plan = GemfileUpgradeAdvisor::Plan
      # The step class of a plan.
      Step = GemfileUpgradeAdvisor::Step
      # The catalogue class.
      Catalogue = GemfileUpgradeAdvisor::Catalogue
      # Raised for an invalid lock file.
      InvalidLockfile = GemfileUpgradeAdvisor::InvalidLockfile
      # Raised for an invalid catalogue.
      InvalidCatalogue = GemfileUpgradeAdvisor::InvalidCatalogue

      # Builds the plan.
      #
      # @param lockfile [String] the text of a Gemfile.lock
      # @param catalogue [Catalogue] the available versions
      # @return [Plan] the plan
      # @raise [InvalidLockfile] when the lock file is invalid
      # @raise [InvalidCatalogue] when the catalogue is not a {Catalogue}
      def self.plan(lockfile, catalogue)
        raise InvalidCatalogue, "catalogue must be a Catalogue" unless catalogue.is_a?(Catalogue)

        Planner.new(Lockfile.parse(lockfile), catalogue).call
      end

      # Builds the plan from two files.
      #
      # @param lockfile_path [String] path of the Gemfile.lock
      # @param catalogue_path [String] path of the catalogue JSON
      # @return [Plan] the plan
      # @raise [InvalidLockfile] when the lock file is unreadable or invalid
      # @raise [InvalidCatalogue] when the catalogue is unreadable or invalid
      def self.plan_files(lockfile_path, catalogue_path)
        plan(read_lockfile(lockfile_path), Catalogue.load(catalogue_path))
      end

      # @param path [String] the lock file path
      # @return [String] its text
      def self.read_lockfile(path)
        if File.size(path.to_s) > Lockfile::MAX_BYTES
          raise InvalidLockfile, "lockfile is larger than #{Lockfile::MAX_BYTES} bytes"
        end

        File.read(path.to_s, encoding: "UTF-8")
      rescue SystemCallError
        raise InvalidLockfile, "cannot read lockfile"
      end
      private_class_method :read_lockfile
    end
  end
end
