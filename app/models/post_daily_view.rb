# frozen_string_literal: true

class PostDailyView < ApplicationRecord
  self.primary_key = %i[post_id viewed_on]
end
