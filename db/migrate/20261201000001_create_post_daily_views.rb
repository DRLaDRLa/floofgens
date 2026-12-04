# frozen_string_literal: true

# Idempotency ledger for the view flusher: one row per (post, UTC day) that received views.
# views_count is monotonic (only ever raised to the latest HyperLogLog estimate), so re-running a
# flush can never double count. Old rows are pruned; the permanent aggregate is post_view_stats.total_views.
class CreatePostDailyViews < ActiveRecord::Migration[8.1]
  def change
    create_table :post_daily_views, primary_key: %i[post_id viewed_on] do |t|
      t.integer :post_id, null: false
      t.date :viewed_on, null: false
      t.bigint :views_count, null: false, default: 0
    end

    add_index :post_daily_views, :viewed_on # pruning
  end
end
