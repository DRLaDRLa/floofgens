# frozen_string_literal: true

FactoryBot.define do
  factory :post_view_count do
    # No foreign key to posts (hot write path), so the id does not have to belong to a real post.
    sequence(:post_id) { |n| 9_000_000 + n }
    total_views { 1 }
    daily_views { 1 }
    daily_on { Time.now.utc.to_date }
    index_dirty { false }
  end
end
