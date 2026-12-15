# frozen_string_literal: true

class AddPostForeignKeysToPostViews < ActiveRecord::Migration[8.1]
  def change
    add_foreign_key :post_view_counts, :posts, column: :post_id, on_delete: :cascade
    add_foreign_key :post_daily_views, :posts, column: :post_id, on_delete: :cascade
  end
end
