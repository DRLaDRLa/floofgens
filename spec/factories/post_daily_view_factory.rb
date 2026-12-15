# frozen_string_literal: true

FactoryBot.define do
  factory :post_daily_view do
    post { create(:post) }
    viewed_on { Time.now.utc.to_date }
    view_count { 1 }
  end
end
