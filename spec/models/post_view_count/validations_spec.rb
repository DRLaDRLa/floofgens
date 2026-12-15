# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                         PostViewCount Validations                            #
# --------------------------------------------------------------------------- #

RSpec.describe PostViewCount do
  include_context "as member"

  # -------------------------------------------------------------------------
  # post_id — presence, uniqueness
  # -------------------------------------------------------------------------
  describe "post_id" do
    it "is invalid when blank" do
      record = build(:post_view_count, post_id: nil)
      expect(record).not_to be_valid
      expect(record.errors[:post_id]).to be_present
    end

    it "is invalid when another row already has it" do
      existing = create(:post_view_count)
      record = build(:post_view_count, post_id: existing.post_id)
      expect(record).not_to be_valid
      expect(record.errors[:post_id]).to be_present
    end
  end

  # -------------------------------------------------------------------------
  # total_views / daily_views — presence, non-negative integer
  # -------------------------------------------------------------------------
  %i[total_views daily_views].each do |attribute|
    describe attribute.to_s do
      it "is invalid when blank" do
        record = build(:post_view_count, attribute => nil)
        expect(record).not_to be_valid
        expect(record.errors[attribute]).to be_present
      end

      it "is invalid when negative" do
        record = build(:post_view_count, attribute => -1)
        expect(record).not_to be_valid
        expect(record.errors[attribute]).to be_present
      end

      it "is invalid when not an integer" do
        record = build(:post_view_count, attribute => 1.5)
        expect(record).not_to be_valid
        expect(record.errors[attribute]).to be_present
      end

      it "is valid at zero" do
        expect(build(:post_view_count, attribute => 0)).to be_valid
      end
    end
  end

  # -------------------------------------------------------------------------
  # daily_on — required once there is a daily count to attach it to
  # -------------------------------------------------------------------------
  describe "daily_on" do
    it "is invalid when there are daily views but no day" do
      record = build(:post_view_count, daily_views: 3, daily_on: nil)
      expect(record).not_to be_valid
      expect(record.errors[:daily_on]).to be_present
    end

    it "may be blank while there are no daily views" do
      expect(build(:post_view_count, daily_views: 0, daily_on: nil)).to be_valid
    end
  end
end
