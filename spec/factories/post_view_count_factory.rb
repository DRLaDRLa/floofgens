# frozen_string_literal: true

FactoryBot.define do
  factory :post_view_count do
    post { create(:post) }
    total_views { 1 }
    daily_views { 1 }
    daily_on { Time.now.utc.to_date }
    index_dirty { false }
  end
end
