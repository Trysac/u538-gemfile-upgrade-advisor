# frozen_string_literal: true

require "open3"
require "rbconfig"
require "tmpdir"

RSpec.describe "README examples" do
  let(:root) { File.expand_path("../../..", __dir__) }

  def run_example(code)
    Dir.mktmpdir do |dir|
      script = File.join(dir, "example.rb")
      File.write(script, code)
      Open3.capture3(RbConfig.ruby, "-I", File.join(root, "lib"), script)
    end
  end

  it "runs every Ruby example exactly as written" do
    blocks = File.read(File.join(root, "README.md")).scan(/^```ruby\n(.*?)^```/m).flatten
    expect(blocks).not_to be_empty
    blocks.each do |code|
      out, err, status = run_example(code)
      expect(status.exitstatus).to eq(0), err
      expect(out).to include("patch")
    end
  end
end
