# frozen_string_literal: true

class PostDailyView < ApplicationRecord
  belongs_to :post

  validates :viewed_on, presence: true, uniqueness: { scope: [:post_id] }
  validates :view_count, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # Delete historic data that is below the minimum threshold.
  # Runs daily through SearchTrendPruneJob.
  def self.prune!(min_count: PostView.daily_view_minimum_count)
    where("viewed_on < ? AND view_count < ?", PostView.today, min_count)
      .in_batches(load: false)
      .delete_all
  end

  def self.search(params)
    q = super

    if params[:post_id].present?
      q = q.where(post_id: params[:post_id].split(",").map(&:to_i))
    end

    q.order(view_count: :desc, post_id: :desc)
  end
end
