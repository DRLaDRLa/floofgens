# frozen_string_literal: true

class UserIpAddress < ApplicationRecord
  belongs_to :user
end
