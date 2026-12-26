# frozen_string_literal: true

class PostDailyView < ApplicationRecord
  belongs_to :post

  validates :viewed_on, presence: true, uniqueness: { scope: [:post_id] }
  validates :view_count, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :for_day_ranked, ->(day) {
    from(
      sanitize_sql([
        <<~SQL.squish,
          (SELECT counts.*, COALESCE(capped.rank, :max_rank + 1) AS rank
          FROM "post_daily_views" AS counts
          LEFT JOIN (
            SELECT top.post_id, ROW_NUMBER() OVER (ORDER BY top.view_count DESC, top.post_id DESC) AS rank
            FROM (
              SELECT post_id, view_count
              FROM "post_daily_views"
              WHERE viewed_on = :day
              ORDER BY view_count DESC, post_id DESC
              LIMIT :max_rank
            ) AS top
          ) AS capped ON capped.post_id = counts.post_id
          WHERE viewed_on = :day) AS "post_daily_views"
        SQL
        {
          day: day.to_date,
          max_rank: PostView.max_rank,
        },
      ]),
    )
  }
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

  def serializable_hash(*)
    PostDailyViewBlueprint.render_as_hash(self).as_json
  end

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

    if params[:post_tags_match].present?
      q = q.where(post_id: Post.tag_match_sql(params[:post_tags_match]))
    end

    q.order(view_count: :desc, post_id: :desc)
  end
end
