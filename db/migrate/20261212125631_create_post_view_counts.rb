# frozen_string_literal: true

class CreatePostViewCounts < ActiveRecord::Migration[8.1]
  def change
    create_table :post_view_counts do |t| # rubocop:disable Rails/CreateTableWithTimestamps
      t.integer :post_id, null: false
      t.bigint :total_views, null: false, default: 0
      t.integer :daily_views, null: false, default: 0
      t.date :daily_on
      t.boolean :index_dirty, null: false, default: false
    end

    add_index :post_view_counts, :post_id, unique: true
    add_index :post_view_counts, :post_id, where: "index_dirty", name: "index_post_view_counts_on_dirty"
    add_index :post_view_counts, %i[total_views post_id]

    create_table :post_daily_views do |t| # rubocop:disable Rails/CreateTableWithTimestamps
      t.integer :post_id, null: false
      t.date :viewed_on, null: false
      t.integer :view_count, null: false, default: 0
    end

    add_index :post_daily_views, %i[post_id viewed_on], unique: true
    add_index :post_daily_views, %i[viewed_on view_count post_id]
  end
end
