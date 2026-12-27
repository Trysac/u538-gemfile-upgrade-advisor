# frozen_string_literal: true

require "json"

# Top-level namespace of the Trysac libraries.
module Trysac
  # Plans Gemfile.lock upgrades from a local catalogue, without network access.
  module GemfileUpgradeAdvisor
    # A local catalogue of available gem versions. No network call is ever made.
    #
    # The JSON format is `{"gems": {"rack": {"available": "3.0.9", "changelog": "logs/rack.md",
    # "changelog_text": "..."}}}`; `changelog` is a relative path inside the catalogue directory and
    # `changelog_text` is inline text; both are optional.
    class Catalogue
      # Largest catalogue accepted, in bytes.
      MAX_BYTES = 5 * 1024 * 1024
      # Most gems accepted.
      MAX_GEMS = 20_000
      # Deepest JSON nesting accepted.
      MAX_NESTING = 8
      # Largest changelog read, in bytes.
      MAX_CHANGELOG_BYTES = 2 * 1024 * 1024
      # Accepted shape of an available version.
      VERSION_FORMAT = /\A\d[0-9A-Za-z.-]{0,63}\z/

      # One catalogue entry.
      Entry = Data.define(:name, :available, :changelog_path, :changelog_text)

      # Reads a catalogue file.
      #
      # @param path [String] the JSON file
      # @return [Catalogue] the catalogue
      # @raise [InvalidCatalogue] when the file is unreadable or invalid
      def self.load(path)
        size = File.size(path.to_s)
        raise InvalidCatalogue, "catalogue is larger than #{MAX_BYTES} bytes" if size > MAX_BYTES

        parse(File.read(path.to_s, encoding: "UTF-8"), base_dir: File.dirname(File.expand_path(path.to_s)))
      rescue SystemCallError
        raise InvalidCatalogue, "cannot read catalogue"
      end

      # Parses catalogue JSON.
      #
      # @param json [String] the JSON text
      # @param base_dir [String, nil] the directory the `changelog` paths are relative to
      # @return [Catalogue] the catalogue
      # @raise [InvalidCatalogue] when the text does not follow the format
      def self.parse(json, base_dir: nil)
        raise InvalidCatalogue, "catalogue must be a String" unless json.is_a?(String)
        raise InvalidCatalogue, "catalogue is larger than #{MAX_BYTES} bytes" if json.bytesize > MAX_BYTES

        data = decode(json)
        gems = data.is_a?(Hash) ? data["gems"] : nil
        raise InvalidCatalogue, "catalogue needs a \"gems\" object" unless gems.is_a?(Hash)
        raise InvalidCatalogue, "catalogue lists more than #{MAX_GEMS} gems" if gems.size > MAX_GEMS

        new(gems.to_h { |name, raw| [name, build_entry(name, raw)] }, base_dir)
      end

      # @param json [String] the JSON text
      # @return [Object] the decoded value
      def self.decode(json)
        JSON.parse(json, max_nesting: MAX_NESTING)
      rescue JSON::ParserError
        raise InvalidCatalogue, "catalogue is not valid JSON"
      end
      private_class_method :decode

      # @param name [String] the gem name
      # @param raw [Object] the decoded entry
      # @return [Entry] the validated entry
      def self.build_entry(name, raw)
        raise InvalidCatalogue, "gem #{name}: expected an object" unless raw.is_a?(Hash)

        available = raw["available"]
        unless available.is_a?(String) && available.match?(VERSION_FORMAT) && Gem::Version.correct?(available)
          raise InvalidCatalogue, "gem #{name}: \"available\" must be a version string"
        end

        Entry.new(name:, available: Gem::Version.new(available), changelog_path: safe_path(name, raw["changelog"]),
                  changelog_text: inline_text(name, raw["changelog_text"]))
      end
      private_class_method :build_entry

      # @param name [String] the gem name
      # @param path [Object] the changelog path
      # @return [String, nil] the path when it is a safe relative path
      def self.safe_path(name, path)
        return nil if path.nil?
        raise InvalidCatalogue, "gem #{name}: unsafe changelog path" unless safe_relative?(path)

        path
      end
      private_class_method :safe_path

      # @param path [Object] a candidate path
      # @return [Boolean] whether it is a non-empty relative path without parent segments
      def self.safe_relative?(path)
        return false unless path.is_a?(String) && !path.empty?
        return false if path.start_with?("/", "\\") || path.match?(/\A[A-Za-z]:/) || path.include?("\0")

        !path.split(%r{[/\\]}).include?("..")
      end
      private_class_method :safe_relative?

      # @param name [String] the gem name
      # @param text [Object] the inline changelog
      # @return [String, nil] the text when valid
      def self.inline_text(name, text)
        return nil if text.nil?

        valid = text.is_a?(String) && text.bytesize <= MAX_CHANGELOG_BYTES
        raise InvalidCatalogue, "gem #{name}: invalid changelog_text" unless valid

        text
      end
      private_class_method :inline_text

      # @param entries [Hash{String => Entry}] the entries by gem name
      # @param base_dir [String, nil] the directory of the changelog files
      def initialize(entries, base_dir = nil)
        @entries = entries.freeze
        @base_dir = base_dir
        freeze
      end

      # @param name [String] a gem name
      # @return [Entry, nil] its entry, or nil when the catalogue has no data
      def entry(name)
        @entries[name.to_s]
      end

      # @return [Array<String>] the sorted gem names
      def names
        @entries.keys.sort
      end

      # @return [Integer] the number of gems
      def size
        @entries.size
      end

      # @param name [String] a gem name
      # @return [String, nil] the changelog text, or nil when there is none
      def changelog(name)
        found = entry(name)
        return nil if found.nil?
        return found.changelog_text if found.changelog_text

        read_file(found.changelog_path)
      end

      private

      def read_file(relative)
        return nil if relative.nil? || @base_dir.nil?

        path = File.join(@base_dir, relative)
        return nil unless inside_base?(path) && File.file?(path) && File.size(path) <= MAX_CHANGELOG_BYTES

        File.read(path, encoding: "UTF-8").scrub
      rescue SystemCallError
        nil
      end

      def inside_base?(path)
        File.realpath(path).start_with?(File.join(File.realpath(@base_dir), ""))
      rescue SystemCallError
        false
      end
    end
  end
end
