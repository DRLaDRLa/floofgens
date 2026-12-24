# frozen_string_literal: true

require "rails_helper"

RSpec.describe Appeal do
  include_context "as admin"

  # -------------------------------------------------------------------------
  # AppealTypes::Flag#can_view?
  # -------------------------------------------------------------------------
  describe "#can_view? (flag type)" do
    let(:appeal) { create(:appeal) }

    it "returns true for staff" do
      expect(appeal.can_view?(create(:janitor_user))).to be true
    end

    it "returns true for the appeal creator" do
      expect(appeal.can_view?(appeal.creator)).to be true
    end

    it "returns false for an unrelated member" do
      expect(appeal.can_view?(create(:user))).to be false
    end
  end
end
