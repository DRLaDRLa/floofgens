# frozen_string_literal: true

class PostDailyView < ApplicationRecord
  validates :post_id, presence: true
  validates :viewed_on, presence: true, uniqueness: { scope: [:post_id] }
  validates :view_count, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # Delete historic data that is below the minimum threshold.
  # Runs daily through SearchTrendPruneJob.
  def self.prune!(min_count: PostView.daily_view_minimum_count)
    where("viewed_on < ? AND count < ?", PostView.today, min_count)
      .in_batches(load: false)
      .delete_all
  end
end
