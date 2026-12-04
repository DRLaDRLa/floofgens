# frozen_string_literal: true

FactoryBot.define do
  factory :post_daily_view do
    sequence(:post_id) { |n| 9_000_000 + n }
    viewed_on { Time.now.utc.to_date }
    view_count { 1 }
  end
end
