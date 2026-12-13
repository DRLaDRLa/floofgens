# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostView::Program do
  # Ruby generated these programs and their answers; the JS test (ViewCounter.test.ts) evaluates the same file.
  it "matches the checked-in parity fixtures (run `rake post_view:dump_fixtures` if this fails)" do
    fixtures = JSON.parse(Rails.root.join("spec/fixtures/post_view/programs.json").read)
    fixtures.each_with_index do |fixture, i|
      js_expr = described_class.js_expr(key: "k" * 32, material: "fixture-#{i}")
      answer = described_class.answer(key: "k" * 32, material: "fixture-#{i}")
      expect(js_expr).to eq(fixture["js"])
      expect(answer.to_s).to eq(fixture["answer"])
    end
  end
end
