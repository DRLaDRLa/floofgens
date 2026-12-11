# frozen_string_literal: true

class PostDailyView < ApplicationRecord
  validates :post_id, presence: true
  validates :viewed_on, presence: true, uniqueness: { scope: [:post_id] }
  validates :view_count, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  def self.prune!(today = PostViews.today)
    cutoff = today - PostViews.ledger_retention_days
    where(viewed_on: ...cutoff).distinct.pluck(:viewed_on).each do |day|
      where(viewed_on: day).delete_all
    end
  end
end
