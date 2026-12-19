# frozen_string_literal: true

class PostDailyView < ApplicationRecord
  belongs_to :post

  validates :viewed_on, presence: true, uniqueness: { scope: [:post_id] }
  validates :view_count, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :for_day_and_post_ranked, ->(day, post_id) {
    from(
      sanitize_sql([
        <<~SQL.squish,
          (SELECT matched.*, (
             SELECT COUNT(*) + 1
              FROM (
                SELECT 1
                FROM "post_daily_views" AS higher
                WHERE higher.viewed_on = matched.viewed_on
                  AND (higher.view_count, higher.post_id) > (matched.view_count, matched.post_id)
                LIMIT ?
              ) AS capped
           ) AS rank
           FROM "post_daily_views" AS matched
           WHERE matched.viewed_on = ? AND matched.post_id = ?) AS "post_daily_views"
        SQL
        PostView.max_rank,
        day.to_date,
        post_id.to_i,
      ]),
    )
  }

  # Delete historic data that is below the minimum threshold.
  # Runs daily through PostViewPruneJob.
  def self.prune!(min_count: PostView.daily_view_minimum_count)
    where("viewed_on < ? AND view_count < ?", PostView.today, min_count)
      .in_batches(load: false)
      .delete_all
  end

  def self.search(params)
    q = super

    if params[:post_id].present?
      q = q.where(post_id: params[:post_id].to_i)
    end

    q.order(view_count: :desc, post_id: :desc)
  end
end
