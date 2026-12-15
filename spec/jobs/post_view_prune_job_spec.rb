# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewPruneJob do
  before do
    allow(PostDailyView).to receive(:prune!)
  end

  it "runs on the low priority queue and never overlaps itself" do
    expect(described_class.get_sidekiq_options).to include("queue" => "low_prio", "lock" => :until_executed)
  end

  it "calls PostDailyView#prune!" do
    described_class.new.perform
    expect(PostDailyView).to have_received(:prune!)
  end
end
