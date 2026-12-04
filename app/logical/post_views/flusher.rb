# frozen_string_literal: true

module PostViews
  # Redis -> PostgreSQL -> OpenSearch. Idempotent and safe to re-run: the ledger value only rises to the latest
  # HLL estimate and total_views only grows by the difference. Run from ONE process at a time (the job is
  # sidekiq-unique). Call inside ApplicationRecord.without_timeout (see PostViewsMaintenanceJob).
  class Flusher
    BATCH = 1_000
    MAX_BATCHES = 200
    INDEX_BATCH = 1_000

    def initialize(counter: Counter.new)
      @counter = counter
    end

    def run(date)
      MAX_BATCHES.times do
        ids = @counter.drain_dirty(date, count: BATCH)
        break if ids.empty?

        begin
          flush_batch(date, ids)
        rescue StandardError
          @counter.requeue_dirty(date, ids) # keep the dirty marks if PG hiccups
          raise
        end
      end
    end

    def prune!(today)
      PostDailyView.where(viewed_on: ...(today - PostViews::LEDGER_RETENTION_DAYS)).in_batches(of: 10_000).delete_all
    end

    # Posts are indexed as whole documents with external versioning (see PostIndex / DocumentStore), so we must
    # NOT issue partial OpenSearch updates: they would bump the document's internal version and make the next
    # regular index write conflict. Instead, the counts live in Post#as_indexed_json and we reindex through the
    # normal BulkIndexUpdateJob. `limit` caps how many posts one run re-indexes.
    def enqueue_index_updates!(limit: 20_000)
      PostViewStat.transaction do
        PostViewStat.claim_dirty!(limit).each_slice(INDEX_BATCH) do |ids|
          BulkIndexUpdateJob.perform_async("Post", ids)
        end
      end
    end

    private

    def flush_batch(date, ids)
      estimates = @counter.estimates(date, ids).select { |_id, n| n.positive? }
      return if estimates.empty?

      PostDailyView.transaction do
        previous = PostDailyView.where(viewed_on: date, post_id: estimates.keys).lock.pluck(:post_id, :views_count).to_h
        deltas = estimates.filter_map { |id, est| [id, est - previous.fetch(id, 0)] if est > previous.fetch(id, 0) }.to_h
        next if deltas.empty?

        PostDailyView.upsert_all(
          deltas.keys.map { |id| { post_id: id, viewed_on: date, views_count: estimates[id] } },
          unique_by: %i[post_id viewed_on], update_only: %i[views_count],
        )
        PostViewStat.apply_deltas!(date, deltas)
      end
    end
  end
end
