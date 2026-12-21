# frozen_string_literal: true

require "rails_helper"

RSpec.describe User do
  describe "#is_blacklisting_user?" do
    let(:target) { create(:user) }

    it "matches plain user metatags" do
      user = build(:user, blacklisted_tags: "user:#{target.name}")
      expect(user.is_blacklisting_user?(target)).to be true
    end

    it "matches protected user metatags with and without space and case-insensitively" do
      [
        "protected: user:#{target.name}",
        "Protected: user:#{target.name.upcase}",
        "protected:user:#{target.name}",
        "  protected:   user:#{target.name}",
        "protected: user:!#{target.id}",
        "protected: username:#{target.name}",
        "protected: userid:#{target.id}",
      ].each do |line|
        user = build(:user, blacklisted_tags: line)
        expect(user.is_blacklisting_user?(target)).to be(true), "expected #{line.inspect} to match"
      end
    end

    it "returns false for blank blacklists, bare protected:, or unrelated entries" do
      [
        nil,
        "",
        "protected:",
        "protected:   ",
        "protected: protected: user:#{target.name}",
        "protected: other_tag",
        "user:someone_else_#{SecureRandom.hex(4)}",
      ].each do |blacklist|
        user = build(:user, blacklisted_tags: blacklist)
        expect(user.is_blacklisting_user?(target)).to be(false), "expected #{blacklist.inspect} not to match"
      end
    end

    it "matches when a protected user line is combined with other lines" do
      user = build(:user, blacklisted_tags: "guro\nprotected: user:#{target.name}\nscat")
      expect(user.is_blacklisting_user?(target)).to be true
    end
  end

  describe "#normalize_blacklisted_tags" do
    include_context "as admin"

    it "preserves the protected: prefix while aliasing tags and keeping comments" do
      create(:active_tag_alias, antecedent_name: "old_tag", consequent_name: "new_tag")
      user = create(:user, blacklisted_tags: "Protected:old_tag # keep note")

      expect(user.blacklisted_tags).to eq("protected: new_tag # keep note")
    end
  end
end
