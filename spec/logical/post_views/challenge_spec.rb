# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViews::Challenge do
  subject(:challenge) { described_class.new(proof_key: "p" * 32, program_key: "g" * 32) }

  let(:t0) { Time.utc(2026, 11, 30, 12, 0, 0) }
  let(:issued) { challenge.issue(identifier: "ip:1.2.3.4", post_id: 7, now: t0) }
  let(:answer) { PostViews::Program.build(key: "g" * 32, material: "ip:1.2.3.4|7|#{issued.iat}").run.to_s }

  def verify(overrides = {})
    challenge.verify(**{ identifier: "ip:1.2.3.4", post_id: 7, iat: issued.iat, proof: issued.proof, answer: answer, now: t0 + 5 }.merge(overrides))
  end

  it("accepts a valid redemption") { expect(verify).to eq(:ok) }
  it("rejects a different post") { expect(verify(post_id: 8)).to eq(:bad_proof) }
  it("rejects a different viewer") { expect(verify(identifier: "ip:9.9.9.9")).to eq(:bad_proof) }
  it("rejects a wrong answer") { expect(verify(answer: "1")).to eq(:bad_answer) }
  it("rejects too-fast redemptions") { expect(verify(now: t0 + 1)).to eq(:too_fast) }
  it("rejects expired tokens") { expect(verify(now: t0 + 7200)).to eq(:expired) }
  it("rejects a tampered timestamp") { expect(verify(iat: issued.iat - 1)).to eq(:bad_proof) }
  it("rejects garbage") { expect(verify(iat: "x")).to eq(:malformed) }

  it "emits JS made only of safe tokens" do
    expect(issued.js).to match(/\Avar x=\d+>>>0;(x=[\w\s.()<>|^+*,'\[\]?:=&\\-]*;)+return x>>>0;\z/)
  end
end

RSpec.describe PostViews::Program do
  it "matches the checked-in parity fixtures (run `rake post_views:dump_fixtures` if this fails)" do
    fixtures = JSON.parse(Rails.root.join("spec/fixtures/post_views/programs.json").read)
    fixtures.each_with_index do |fixture, i|
      program = described_class.build(key: "k" * 32, material: "fixture-#{i}")
      expect(program.to_js).to eq(fixture["js"])
      expect(program.run.to_s).to eq(fixture["answer"])
    end
  end
end
