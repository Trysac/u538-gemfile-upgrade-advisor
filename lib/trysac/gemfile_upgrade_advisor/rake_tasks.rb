# frozen_string_literal: true

require "rake"
require_relative "../gemfile_upgrade_advisor"

namespace :upgrade do
  desc "Print the upgrade plan as Markdown: rake upgrade:plan[Gemfile.lock,catalogue.json]"
  task :plan, %i[lockfile catalogue] do |_task, args|
    if args[:lockfile].to_s.empty? || args[:catalogue].to_s.empty?
      raise ArgumentError, "usage: rake upgrade:plan[Gemfile.lock,catalogue.json]"
    end

    advisor = Trysac::GemfileUpgradeAdvisor::UpgradeAdvisor
    puts advisor.plan_files(args[:lockfile], args[:catalogue]).to_markdown
  end
end
