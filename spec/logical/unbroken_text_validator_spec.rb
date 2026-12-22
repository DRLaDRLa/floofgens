# frozen_string_literal: true

require "rails_helper"

RSpec.describe UnbrokenTextValidator do
  include_context "as admin"

  def errors_for(body)
    record = build(:wiki_page, body: body)
    record.valid?
    record.errors[:body]
  end

  ["filler_text_", "a@1", "~/", "./"].each do |unit|
    it "rejects a long run of #{unit.inspect}" do
      expect(errors_for("hello #{unit * 1_000} world")).to include(/without any spaces/)
    end
  end

  it "accepts a run of exactly the maximum length, but not one longer" do
    expect(errors_for("a_" * 500)).to be_empty
    expect(errors_for("#{'a_' * 500}a")).to be_present
  end

  it "accepts long text broken up by whitespace or markup" do
    expect(errors_for("some_tag " * 1_000)).to be_empty
    expect(errors_for("[[some_tag]]" * 1_000)).to be_empty
  end

  it "accepts long purely alphanumeric runs" do
    expect(errors_for("A" * 5_000)).to be_empty
  end

  it "does not block unrelated changes to records that already contain a long run" do
    user = create(:user)
    user.update_columns(profile_about: "a_" * 1_000)
    expect(user.reload.update(custom_title: "hello")).to be(true)
    expect(user.update(profile_about: "b_" * 1_000)).to be(false)
  end

  {
    Comment => %i[body],
    Dmail => %i[body],
    ForumPost => %i[body],
    User => %i[profile_about profile_artinfo],
    UserFeedback => %i[body],
    WikiPage => %i[body],
  }.each do |model, attributes|
    it "is applied to #{model.name}" do
      validated = model.validators.grep(described_class).flat_map(&:attributes)
      expect(validated).to match_array(attributes)
    end
  end
end
