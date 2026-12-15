# frozen_string_literal: true

# Serves sequential (a<id>/b<id>) pagination within a day, which otherwise walks the primary key.
class AddDayIdIndexToSearchTrends < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    SearchTrend.without_timeout do
      add_index :search_trends, %i[day id], algorithm: :concurrently, if_not_exists: true
    end
  end

  def down
    remove_index :search_trends, %i[day id], algorithm: :concurrently, if_exists: true
  end
end
