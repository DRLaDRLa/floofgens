# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewsFlushJob do
  let(:flusher) { class_double(PostViews::Flusher).as_stubbed_const }

  before do
    allow(PostViews).to receive(:enabled?).and_return(true)
    allow(flusher).to receive(:run).and_return(nil)
  end

  it "runs on the default queue and never overlaps itself" do
    expect(described_class.get_sidekiq_options).to include("queue" => "default", "lock" => :until_executed)
  end

  it "does nothing while the feature is disabled" do
    allow(PostViews).to receive(:enabled?).and_return(false)
    described_class.new.perform
    expect(flusher).not_to have_received(:run)
  end

  it "flushes yesterday first, then today, while yesterday's keys still exist" do
    travel_to(Time.utc(2026, 12, 2, 0, 59)) do
      described_class.new.perform
    end
    expect(flusher).to have_received(:run).with(Date.new(2026, 12, 1)).ordered
    expect(flusher).to have_received(:run).with(Date.new(2026, 12, 2)).ordered
  end

  it "flushes only today once yesterday's keys have expired" do
    travel_to(Time.utc(2026, 12, 2, 1, 0)) do
      described_class.new.perform
    end
    expect(flusher).to have_received(:run).once.with(Date.new(2026, 12, 2))
  end
end
