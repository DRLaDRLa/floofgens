# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViews::Program do
  # Ruby generated these programs and their answers; the JS test (ViewCounter.test.ts) evaluates the same file.
  it "matches the checked-in parity fixtures (run `rake post_views:dump_fixtures` if this fails)" do
    fixtures = JSON.parse(Rails.root.join("spec/fixtures/post_views/programs.json").read)
    fixtures.each_with_index do |fixture, i|
      program = described_class.build(key: "k" * 32, material: "fixture-#{i}")
      expect(program.to_js).to eq(fixture["js"])
      expect(program.run.to_s).to eq(fixture["answer"])
    end
  end
end
