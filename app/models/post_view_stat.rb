# frozen_string_literal: true

class PostViewStat < ApplicationRecord
  self.primary_key = :post_id

  # [total, views today] for one post. daily_views is only meaningful while daily_on is today;
  # there is no rollover job, so a stale day reads as 0.
  def self.value_for(id, today: PostViews.today)
    total, daily, on = where(post_id: id).pick(:total_views, :daily_views, :daily_on)
    [total.to_i, on == today ? daily.to_i : 0]
  end

  # Total views for one post; what the search index stores.
  def self.total_for(id)
    where(post_id: id).pick(:total_views).to_i
  end

  # { post_id => total_views } for a set of posts; used while bulk-building index documents.
  def self.totals_for(post_ids)
    ids = Array(post_ids).map(&:to_i).uniq
    return {} if ids.empty?

    where(post_id: ids).pluck(:post_id, :total_views).to_h
  end

  # deltas: { post_id => new_unique_viewers_since_last_flush } for `date`. One atomic statement.
  def self.apply_deltas!(date, deltas)
    values = deltas.map { |id, delta| "(#{Integer(id)}, #{Integer(delta)})" }.join(",")
    day = connection.quote(date)
    connection.execute(<<~SQL.squish)
      INSERT INTO post_view_stats AS s (post_id, total_views, daily_views, daily_on, index_dirty, updated_at)
      SELECT v.post_id, v.delta, v.delta, #{day}::date, TRUE, now()
      FROM (VALUES #{values}) AS v(post_id, delta)
      ON CONFLICT (post_id) DO UPDATE SET
        total_views = s.total_views + EXCLUDED.total_views,
        daily_views = CASE
          WHEN s.daily_on = EXCLUDED.daily_on THEN s.daily_views + EXCLUDED.daily_views
          WHEN s.daily_on IS NULL OR s.daily_on < EXCLUDED.daily_on THEN EXCLUDED.daily_views
          ELSE s.daily_views
        END,
        daily_on = GREATEST(s.daily_on, EXCLUDED.daily_on),
        index_dirty = TRUE,
        updated_at = now()
    SQL
  end

  # Atomically claims up to `limit` dirty rows (clears the flag, returns their ids). Callers enqueue the
  # reindex in the same transaction so a failed enqueue rolls the flag back.
  def self.claim_dirty!(limit)
    connection.select_values(<<~SQL.squish).map(&:to_i)
      UPDATE post_view_stats SET index_dirty = FALSE
      WHERE post_id IN (SELECT post_id FROM post_view_stats WHERE index_dirty ORDER BY post_id LIMIT #{Integer(limit)} FOR UPDATE SKIP LOCKED)
      RETURNING post_id
    SQL
  end
end
