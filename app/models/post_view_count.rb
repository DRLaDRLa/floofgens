# frozen_string_literal: true

class PostViewCount < ApplicationRecord
  belongs_to :post

  validates :post_id, uniqueness: true
  validates :total_views, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :daily_views, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :daily_on, presence: true, if: -> { daily_views.to_i > 0 }

  scope :ranked, -> {
    from(
      sanitize_sql([
        <<~SQL.squish,
          (SELECT counts.*, COALESCE(capped.rank, :max_rank + 1) AS rank
          FROM "post_view_counts" AS counts
          LEFT JOIN (
            SELECT top.post_id, ROW_NUMBER() OVER (ORDER BY top.total_views DESC, top.post_id DESC) AS rank
            FROM (
              SELECT post_id, total_views
              FROM "post_view_counts"
              ORDER BY total_views DESC, post_id DESC
              LIMIT :max_rank
            ) AS top
          ) AS capped ON capped.post_id = counts.post_id) AS "post_view_counts"
        SQL
        { max_rank: PostView.max_rank },
      ]),
    )
  }
  scope :for_post_ranked, ->(post_id) {
    from(
      sanitize_sql([
        <<~SQL.squish,
          (SELECT matched.*, (
             SELECT COUNT(*) + 1
              FROM (
                SELECT 1
                FROM "post_view_counts" AS higher
                WHERE (higher.total_views, higher.post_id) > (matched.total_views, matched.post_id)
                LIMIT ?
              ) AS capped
           ) AS rank
           FROM "post_view_counts" AS matched
           WHERE matched.post_id = ?) AS "post_view_counts"
        SQL
        PostView.max_rank,
        post_id.to_i,
      ]),
    )
  }

  def serializable_hash(*)
    PostViewCountBlueprint.render_as_hash(self).as_json
  end

  # [total, daily] views for one post
  def self.value_for(id)
    total, daily, on = PostViewCount.where(post_id: id).pick(:total_views, :daily_views, :daily_on)
    [total.to_i, on == PostView.today ? daily.to_i : 0]
  end

  # Total views for one post
  def self.total_for(id)
    PostViewCount.where(post_id: id).pick(:total_views).to_i
  end

  # { post_id => total_views }, for a batch of post ids.
  def self.totals_for(post_ids)
    return {} if post_ids.empty?
    PostViewCount.where(post_id: post_ids).pluck(:post_id, :total_views).to_h
  end

  # Atomically claims up to `limit` dirty rows (clears the flag, returns the id)
  def self.claim_dirty!(limit)
    connection.select_values(<<~SQL.squish).map(&:to_i)
      UPDATE post_view_counts SET index_dirty = FALSE
      WHERE post_id IN (SELECT post_id FROM post_view_counts WHERE index_dirty ORDER BY post_id LIMIT #{Integer(limit)} FOR UPDATE SKIP LOCKED)
      RETURNING post_id
    SQL
  end

  def self.search(params)
    q = super

    if params[:post_id].present?
      q = q.where(post_id: params[:post_id].to_i)
    end

    if params[:post_tags_match].present?
      q = q.where(post_id: Post.tag_match_sql(params[:post_tags_match]))
    end

    q.order(total_views: :desc, post_id: :desc)
  end
end
