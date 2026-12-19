# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                    PostDisapproval Instance Methods                         #
# --------------------------------------------------------------------------- #

RSpec.describe PostDisapproval do
  # -------------------------------------------------------------------------
  # #initialize_attributes
  # -------------------------------------------------------------------------
  describe "#initialize_attributes" do
    let(:user) { create(:user) }

    before do
      CurrentUser.user    = user
      CurrentUser.ip_addr = "127.0.0.1"
    end

    after do
      CurrentUser.user    = nil
      CurrentUser.ip_addr = nil
    end

    it "sets user_id from CurrentUser when not provided" do
      record = PostDisapproval.new(post: create(:post), reason: "other")
      expect(record.user_id).to eq(user.id)
    end

    it "does not overwrite an explicitly provided user_id" do
      other_user = create(:user)
      record = PostDisapproval.new(post: create(:post), user: other_user, reason: "other")
      expect(record.user_id).to eq(other_user.id)
    end

    it "does not run on an existing (persisted) record" do
      record = create(:post_disapproval, user: user)
      original_user_id = record.user_id

      other_user = create(:user)
      CurrentUser.user = other_user

      # Reload triggers after_initialize but new_record? is false — user_id must not change
      record.reload
      expect(record.user_id).to eq(original_user_id)
    end
  end

  # -------------------------------------------------------------------------
  # #reason_label
  # -------------------------------------------------------------------------
  describe "#reason_label" do
    before do
      allow(Danbooru.config.custom_configuration).to receive(:post_disapproval_reasons).and_return(
        [
          { key: "borderline_quality", label: "Borderline Quality", summary: "it does not meet the quality standards", quick: true },
          { key: "borderline_relevancy", label: "Borderline Relevancy", summary: "it is not relevant to the site", quick: true, default: true },
          { key: "potential_piracy", label: "Potential Piracy", summary: "it may be pirated content" },
          { key: "ai_generated", label: "AI Generated", summary: "it may be AI generated" },
          { key: "other", label: "Other" },
        ],
      )
    end

    it "returns the configured label" do
      expect(PostDisapproval.new(reason: "ai_generated", user_id: 1).reason_label).to eq("AI Generated")
    end

    it "humanizes a reason that is not configured" do
      expect(PostDisapproval.new(reason: "legacy", user_id: 1).reason_label).to eq("Legacy")
    end
  end
end
