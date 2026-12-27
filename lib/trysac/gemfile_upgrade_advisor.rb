# frozen_string_literal: true

require_relative "gemfile_upgrade_advisor/version"
require_relative "gemfile_upgrade_advisor/blank_input_error"
require_relative "gemfile_upgrade_advisor/text"

# The namespace of the Trysac factory's Ruby libraries.
module Trysac
  # Reads Gemfile.lock and builds an upgrade plan ordered by risk, with version jumps, shared constraints and changelog notes
  module GemfileUpgradeAdvisor
  end
end
