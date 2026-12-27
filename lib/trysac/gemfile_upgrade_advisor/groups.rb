# frozen_string_literal: true

module Trysac
  module GemfileUpgradeAdvisor
    # Finds the gems that must move together: gems joined by an exact (`= x`) constraint.
    module Groups
      # @param names [Array<String>] the names of the gems that can be upgraded
      # @param specs [Array<Lockfile::Locked>] every locked gem
      # @return [Array<Array<String>>] the groups, each with sorted names, in sorted order
      def self.components(names, specs)
        parent = names.to_h { |name| [name, name] }
        specs.each { |spec| join_exact(parent, spec) if parent.key?(spec.name) }
        names.group_by { |name| root(parent, name) }.values.map(&:sort).sort
      end

      # @param parent [Hash] the union-find parents
      # @param spec [Lockfile::Locked] a candidate gem whose exact constraints join its dependencies
      # @return [void]
      def self.join_exact(parent, spec)
        spec.dependencies.each do |dep|
          union(parent, spec.name, dep.name) if parent.key?(dep.name) && dep.requirement.exact?
        end
      end
      private_class_method :join_exact

      # @param parent [Hash] the union-find parents
      # @param name [String] a gem name
      # @return [String] the representative of its group
      def self.root(parent, name)
        name = parent[name] while parent[name] != name
        name
      end
      private_class_method :root

      # @param parent [Hash] the union-find parents
      # @param first [String] a gem name
      # @param second [String] another gem name
      # @return [void]
      def self.union(parent, first, second)
        parent[root(parent, first)] = root(parent, second)
      end
      private_class_method :union
    end
  end
end
