# frozen_string_literal: true

require "rails_helper"

# Redis itself is faked: this covers the key names, the arguments handed to the Lua script and the result mapping.
# The script's behaviour needs a real Redis.
RSpec.describe PostViews::Counter do
  let(:redis) { instance_double(Redis) }
  let(:date) { Date.new(2026, 12, 1) }

  before { allow(PostViews).to receive_messages(redis: redis, max_new_hll_per_day: 100) }

  describe ".record" do
    before { allow(PostViews).to receive(:with_redis).and_yield(redis) }

    it "runs the script against the day's keys" do
      allow(redis).to receive(:evalsha).and_return(1)

      result = described_class.record(post_id: 7, identifier: "ip:1.2.3.4", date: date)

      expect(result).to eq(:counted)
      expect(redis).to have_received(:evalsha).with(
        anything,
        keys: ["pv:hll:20261201:7", "pv:dirty:20261201", "pv:budget:20261201"],
        argv: [match(/\A\h{32}\z/), PostViews.day_expiry(date).to_s, "100", "7"],
      )
    end

    it "maps the script's result" do
      { 1 => :counted, 0 => :duplicate, -1 => :dropped }.each do |script_result, outcome|
        allow(redis).to receive(:evalsha).and_return(script_result)
        expect(described_class.record(post_id: 7, identifier: "ip:1.2.3.4", date: date)).to eq(outcome)
      end
    end

    it "reports :error when Redis is unavailable" do
      allow(PostViews).to receive(:with_redis).and_return(nil)
      expect(described_class.record(post_id: 7, identifier: "ip:1.2.3.4", date: date)).to eq(:error)
    end

    it "derives the fingerprint from the viewer, the post and the day" do
      fingerprints = []
      allow(redis).to receive(:evalsha) do |_sha, **args|
        fingerprints << args[:argv].first
        1
      end

      described_class.record(post_id: 7, identifier: "ip:1.2.3.4", date: date)
      described_class.record(post_id: 7, identifier: "ip:1.2.3.4", date: date)
      described_class.record(post_id: 7, identifier: "ip:9.9.9.9", date: date)
      described_class.record(post_id: 8, identifier: "ip:1.2.3.4", date: date)
      described_class.record(post_id: 7, identifier: "ip:1.2.3.4", date: date + 1)

      expect(fingerprints.uniq.size).to eq(4)
      expect(fingerprints[0]).to eq(fingerprints[1])
    end
  end

  describe "flusher side" do
    it "drains dirty ids as integers" do
      allow(redis).to receive(:spop).with("pv:dirty:20261201", 1000).and_return(%w[3 4])
      expect(described_class.drain_dirty(date)).to eq([3, 4])
    end

    it "drains nothing when the set is missing" do
      allow(redis).to receive(:spop).and_return(nil)
      expect(described_class.drain_dirty(date)).to eq([])
    end

    it "requeues ids" do
      allow(redis).to receive(:sadd)

      described_class.requeue_dirty(date, [3, 4])

      expect(redis).to have_received(:sadd).with("pv:dirty:20261201", [3, 4])
    end

    it "returns one estimate per id, in order, from a single pipeline" do
      pipe = Struct.new(:keys) { def pfcount(key) = keys << key }.new([])
      allow(redis).to receive(:pipelined).and_yield(pipe).and_return([5, 0])

      expect(described_class.estimates(date, [3, 4])).to eq([5, 0])
      expect(pipe.keys).to eq(["pv:hll:20261201:3", "pv:hll:20261201:4"])
    end
  end
end
