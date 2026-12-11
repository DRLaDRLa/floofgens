# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViews::Challenge do
  let(:identifier) { "ip:1.2.3.4" }
  let(:t0) { Time.utc(2026, 11, 30, 12, 0, 0) }
  let(:issued) { described_class.create(identifier: identifier, post_id: 7, now: t0) }
  # What the browser would compute by running issued.js (the Ruby twin of that program).
  let(:answer) { described_class.send(:program_for, identifier, 7, issued.iat).run.to_s }

  before do
    # Danbooru.config can't be stubbed directly (see spec/README.md), so stub the PostViews accessors.
    allow(PostViews).to receive_messages(dwell_seconds: 2, challenge_max_age: 3600)
  end

  def verify(**overrides)
    described_class.verify(identifier: identifier, post_id: 7, iat: issued.iat, proof: issued.proof, answer: answer, now: t0 + 5, **overrides)
  end

  describe ".verify" do
    it("accepts a valid redemption") { expect(verify).to eq(:ok) }
    it("rejects a different post") { expect(verify(post_id: 8)).to eq(:bad_proof) }
    it("rejects a different viewer") { expect(verify(identifier: "ip:9.9.9.9")).to eq(:bad_proof) }
    it("rejects a wrong answer") { expect(verify(answer: "1")).to eq(:bad_answer) }
    it("rejects a tampered timestamp") { expect(verify(iat: issued.iat - 1)).to eq(:bad_proof) }
    it("rejects garbage") { expect(verify(iat: "x")).to eq(:malformed) }
    it("rejects a missing proof") { expect(verify(proof: nil)).to eq(:bad_proof) }

    it "rejects redemptions faster than the dwell time allows" do
      expect(verify(now: t0)).to eq(:too_fast)
      expect(verify(now: t0 + 1)).to eq(:ok) # dwell 2s minus 1s of slack
    end

    it "rejects expired tokens, but only past the maximum age" do
      expect(verify(now: t0 + 3600)).to eq(:ok)
      expect(verify(now: t0 + 3601)).to eq(:expired)
    end

    it "derives the minimum age from the configured dwell time" do
      allow(PostViews).to receive(:dwell_seconds).and_return(5)
      expect(verify(now: t0 + 3)).to eq(:too_fast)
      expect(verify(now: t0 + 4)).to eq(:ok)
    end

    # The parts are joined with a separator; without one, "user:7" + 12 and "user:71" + 2 hash the same string.
    it "does not let a proof for one (viewer, post) pair verify for another that concatenates the same" do
      issued_a = described_class.create(identifier: "user:7", post_id: 12, now: t0)
      answer_a = described_class.send(:program_for, "user:7", 12, issued_a.iat).run.to_s

      result = described_class.verify(identifier: "user:71", post_id: 2, iat: issued_a.iat, proof: issued_a.proof, answer: answer_a, now: t0 + 5)

      expect(result).to eq(:bad_proof)
    end
  end

  describe ".create" do
    it "is deterministic for the same inputs" do
      expect(described_class.create(identifier: identifier, post_id: 7, now: t0)).to eq(issued)
    end

    it "issues a different program and proof for a different post, viewer or moment" do
      others = [
        described_class.create(identifier: identifier, post_id: 8, now: t0),
        described_class.create(identifier: "ip:9.9.9.9", post_id: 7, now: t0),
        described_class.create(identifier: identifier, post_id: 7, now: t0 + 1),
      ]
      others.each do |other|
        expect(other.js).not_to eq(issued.js)
        expect(other.proof).not_to eq(issued.proof)
      end
    end

    # The JS is dropped into the page unescaped, so it must be made of nothing but the known step shapes.
    it "emits JS made only of the known integer-only steps" do
      step = /x=\(x\^\d+\)>>>0;|x=\(x\+\d+\)>>>0;|x=Math\.imul\(x,\d+\)>>>0;|x=\(\(x<<\d+\)\|\(x>>>\d+\)\)>>>0;|x=\(x\^\(x>>>\d+\)\)>>>0;/
      expect(issued.js).to match(/\Avar x=\d+>>>0;(?:#{step.source})+return x>>>0;\z/)
    end
  end

  it "uses different keys for the proof and for the program" do
    expect(described_class.send(:proof_key)).not_to eq(described_class.send(:program_key))
  end
end
