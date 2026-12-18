# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/populate")

RSpec.describe Populate::PostViews do
  include_context "as admin"

  let(:posts) { create_list(:post, 3) }
  let(:today) { PostView.today }

  before { allow(PostView).to receive(:daily_view_minimum_count).and_return(1) }

  def populate(**)
    expect { described_class.new(**).call }.to output.to_stdout
  end

  it "creates a daily row per post and day, and a total per post" do
    populate(days: 2, posts_count: 3, posts: posts, reindex: false)

    expect(PostDailyView.count).to eq(6)
    expect(PostDailyView.distinct.count(:post_id)).to eq(3)
    expect(PostViewCount.count).to eq(3)
    expect(PostViewCount.pluck(:post_id)).to match_array(posts.map(&:id))
  end

  it "makes each post's figures agree with each other" do
    populate(days: 3, posts_count: 3, posts: posts, reindex: false)

    PostViewCount.find_each do |stat|
      days = PostDailyView.where(post_id: stat.post_id)
      expect(stat.total_views).to be >= days.sum(:view_count)
      expect(stat.daily_on).to eq(today)
      expect(stat.daily_views).to eq(days.find_by!(viewed_on: today).view_count)
    end
  end

  it "keeps no row for days below the minimum, but still counts them in the total" do
    allow(PostView).to receive(:daily_view_minimum_count).and_return(1_000_000)

    populate(days: 2, posts_count: 3, posts: posts, reindex: false)

    expect(PostDailyView.count).to eq(0)
    expect(PostViewCount.count).to eq(3)
    expect(PostViewCount.pluck(:total_views)).to all(be > 0)
  end

  it "removes a row left by an earlier run that is now below the minimum" do
    post = posts.first
    PostDailyView.create!(post_id: post.id, viewed_on: today, view_count: 9)
    allow(PostView).to receive(:daily_view_minimum_count).and_return(1_000_000)

    populate(days: 1, posts_count: 1, posts: [post], reindex: false)

    expect(PostDailyView.where(post_id: post.id)).to be_empty
  end

  it "can be run again without adding rows" do
    populate(days: 2, posts_count: 3, posts: posts, reindex: false)
    counts = [PostDailyView.count, PostViewCount.count]

    populate(days: 2, posts_count: 3, posts: posts, reindex: false)

    expect([PostDailyView.count, PostViewCount.count]).to eq(counts)
  end

  it "never goes back further than MAX_DAYS" do
    populate(days: described_class::MAX_DAYS + 10, posts_count: 1, posts: posts.first(1), reindex: false)

    expect(PostDailyView.count).to eq(described_class::MAX_DAYS)
  end

  context "when no posts are given" do
    let!(:existing) { create_list(:post, 3) }

    it "picks random existing posts" do
      populate(days: 1, posts_count: 2, reindex: false)

      expect(PostViewCount.count).to eq(2)
      expect(PostViewCount.pluck(:post_id)).to all(be_in(existing.map(&:id)))
    end
  end

  it "says so, and creates nothing, when there are no posts" do
    expect { described_class.new(days: 1, posts_count: 2, reindex: false).call }.to output(/No posts/).to_stdout

    expect(PostDailyView.count).to eq(0)
    expect(PostViewCount.count).to eq(0)
  end

  it "does nothing for zero days and posts" do
    expect(described_class.new(days: 0, posts_count: 0).call).to be_nil
    expect(PostDailyView.count).to eq(0)
    expect(PostViewCount.count).to eq(0)
  end

  describe "reindexing" do
    before { allow(Populate::Reindex).to receive(:call) }

    it "indexes the posts, so nothing is left for the index job" do
      populate(days: 1, posts_count: 3, posts: posts)

      expect(Populate::Reindex).to have_received(:call).with(match_array(posts.map(&:id)), versions: false)
      expect(PostViewCount.where(index_dirty: true)).to be_empty
    end

    it "marks the posts for the index job instead when asked not to reindex" do
      populate(days: 1, posts_count: 3, posts: posts, reindex: false)

      expect(Populate::Reindex).not_to have_received(:call)
      expect(PostViewCount.where(index_dirty: true).count).to eq(3)
    end
  end
end
