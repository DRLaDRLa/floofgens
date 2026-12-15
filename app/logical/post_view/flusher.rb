# frozen_string_literal: true

module PostView
  # Flush from Redis to Postgres, then update OpenSearch indices.
  # Designed to be incremental, so it doesn't have to run on any specific schedule,
  # except that Redis only keeps views for a day plus a bit more.
  # The trade-off is mostly latency between view counting and when they show to the users.
  class Flusher
    BATCH = 1_000
    MAX_BATCHES = 200
    INDEX_BATCH = 5_000

    def self.run(date)
      MAX_BATCHES.times do
        ids = Counter.drain_dirty(date, count: BATCH)
        break if ids.empty?

        begin
          flush_batch(date, ids)
        rescue StandardError
          Counter.requeue_dirty(date, ids)
          raise
        end
      end
    end

    def self.index_view_counts!(limit: 50_000)
      PostViewCount.claim_dirty!(limit).each_slice(INDEX_BATCH) do |ids|
        Post.without_timeout do
          Post.document_store.import(query: { id: ids })
        end
      rescue StandardError
        PostViewCount.where(post_id: ids).update_all(index_dirty: true)
        raise
      end
    end

    private_class_method def self.flush_batch(date, ids)
      counts = Counter.estimates(date, ids)

      # ids and counts are parallel arrays of integers
      sql = PostDailyView.sanitize_sql_array([<<~SQL.squish, { date: date, ids: ids, counts: counts }])
        WITH input AS (
          SELECT t.post_id, t.view_count
          FROM unnest(ARRAY[:ids]::bigint[], ARRAY[:counts]::bigint[]) AS t(post_id, view_count)
          JOIN posts p ON p.id = t.post_id
          WHERE t.view_count > 0
          ORDER BY t.post_id
        ),
        prev AS (
          SELECT post_id, view_count
          FROM post_daily_views
          WHERE viewed_on = CAST(:date AS date)
            AND post_id IN (SELECT post_id FROM input)
        ),
        changed AS (
          INSERT INTO post_daily_views AS d
            (post_id, viewed_on, view_count)
          SELECT post_id, CAST(:date AS date), view_count
          FROM input
          ORDER BY post_id
          ON CONFLICT (post_id, viewed_on) DO UPDATE
            SET view_count = EXCLUDED.view_count
            WHERE EXCLUDED.view_count > d.view_count
          RETURNING post_id, view_count
        )
        INSERT INTO post_view_counts AS s
          (post_id, total_views, daily_views, daily_on, index_dirty)
        SELECT c.post_id, c.view_count - COALESCE(p.view_count, 0),
              c.view_count, CAST(:date AS date), TRUE
        FROM changed c
        LEFT JOIN prev p USING (post_id)
        ORDER BY c.post_id
        ON CONFLICT (post_id) DO UPDATE SET
          total_views = s.total_views + EXCLUDED.total_views,
          daily_views = CASE
            WHEN s.daily_on > EXCLUDED.daily_on THEN s.daily_views
            ELSE EXCLUDED.daily_views
          END,
          daily_on = GREATEST(s.daily_on, EXCLUDED.daily_on),
          index_dirty = TRUE
      SQL

      PostDailyView.transaction do
        PostDailyView.connection.execute(
          PostDailyView.sanitize_sql_array(
            ["SELECT pg_advisory_xact_lock(hashtext('flush_views'), hashtext(?))", date.to_s],
          ),
        )
        PostDailyView.connection.execute(sql)
      end
    end
  end
end
