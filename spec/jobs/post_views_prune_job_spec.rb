# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewsPruneJob do
  it "runs on the low priority queue and never overlaps itself" do
    expect(described_class.get_sidekiq_options).to include("queue" => "low_prio", "lock" => :until_executed)
  end

  it "deletes ledger rows past the retention window and keeps the rest" do
    today = PostViews.today
    PostDailyView.create!(post_id: 1, viewed_on: today - PostViews.ledger_retention_days - 1, view_count: 1)
    PostDailyView.create!(post_id: 2, viewed_on: today - PostViews.ledger_retention_days, view_count: 1)

    described_class.new.perform

    expect(PostDailyView.pluck(:post_id)).to eq([2])
  end

  it "catches up on a missed day, because the cutoff is relative to today" do
    today = PostViews.today
    PostDailyView.create!(post_id: 1, viewed_on: today - PostViews.ledger_retention_days - 5, view_count: 1)

    described_class.new.perform

    expect(PostDailyView.count).to eq(0)
  end
end
