# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                         PostDailyView Validations                           #
# --------------------------------------------------------------------------- #

RSpec.describe PostDailyView do
  include_context "as member"

  # -------------------------------------------------------------------------
  # post_id / viewed_on — presence
  # -------------------------------------------------------------------------
  %i[post_id viewed_on].each do |attribute|
    describe attribute.to_s do
      it "is invalid when blank" do
        record = build(:post_daily_view, attribute => nil)
        expect(record).not_to be_valid
        expect(record.errors[attribute]).to be_present
      end
    end
  end

  # -------------------------------------------------------------------------
  # view_count — presence, non-negative integer
  # -------------------------------------------------------------------------
  describe "view_count" do
    it "is invalid when blank" do
      record = build(:post_daily_view, view_count: nil)
      expect(record).not_to be_valid
      expect(record.errors[:view_count]).to be_present
    end

    it "is invalid when negative" do
      record = build(:post_daily_view, view_count: -1)
      expect(record).not_to be_valid
      expect(record.errors[:view_count]).to be_present
    end

    it "is invalid when not an integer" do
      record = build(:post_daily_view, view_count: 1.5)
      expect(record).not_to be_valid
      expect(record.errors[:view_count]).to be_present
    end

    it "is valid at zero" do
      expect(build(:post_daily_view, view_count: 0)).to be_valid
    end
  end

  # -------------------------------------------------------------------------
  # (post_id, viewed_on) — uniqueness
  # -------------------------------------------------------------------------
  describe "uniqueness" do
    let!(:existing) { create(:post_daily_view) }

    it "is invalid for the same post on the same day" do
      record = build(:post_daily_view, post_id: existing.post_id, viewed_on: existing.viewed_on)
      expect(record).not_to be_valid
      expect(record.errors[:viewed_on]).to be_present
    end

    it "allows the same post on another day" do
      expect(build(:post_daily_view, post_id: existing.post_id, viewed_on: existing.viewed_on - 1)).to be_valid
    end

    it "allows another post on the same day" do
      expect(build(:post_daily_view, viewed_on: existing.viewed_on)).to be_valid
    end
  end
end
