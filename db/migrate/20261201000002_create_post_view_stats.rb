# frozen_string_literal: true

# Sparse: rows exist only for posts that have been viewed. `posts` is untouched.
# No FK to posts on purpose (hot write path); rows for hard-deleted posts are harmless.
class CreatePostViewStats < ActiveRecord::Migration[8.1]
  def change
    # Array form = plain PRIMARY KEY (post_id) with no serial/sequence; `primary_key: true` on the column would add one.
    create_table :post_view_stats, primary_key: [:post_id] do |t|
      t.integer :post_id, null: false
      t.bigint :total_views, null: false, default: 0
      t.integer :daily_views, null: false, default: 0
      t.date :daily_on # the UTC day daily_views refers to; today's count is derived at read time (PostViewStat.value_for)
      t.boolean :index_dirty, null: false, default: false
      t.datetime :updated_at, null: false
    end

    # Partial index stays tiny. Sorting by views happens in OpenSearch, so no btree on the counters.
    add_index :post_view_stats, :post_id, where: "index_dirty", name: "index_post_view_stats_on_dirty"
  end
end
