# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                          PostViewStat Factory                               #
# --------------------------------------------------------------------------- #

RSpec.describe PostViewStat do
  describe "factory" do
    it "produces a valid record with build" do
      record = build(:post_view_stat)
      expect(record).to be_valid, record.errors.full_messages.join(", ")
    end

    it "produces a persisted record with create" do
      record = create(:post_view_stat)
      expect(record).to be_persisted
    end
  end
end
