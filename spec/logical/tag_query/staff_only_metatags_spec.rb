# frozen_string_literal: true

require "rails_helper"

# viewcount: and order:viewcount are staff only. For everyone else they are ignored (like flaggedby:/flagnote:),
# so a non-staff search behaves as if the term had not been typed, and nothing is revealed through the autocomplete.
RSpec.describe TagQuery, type: :model do
  include_context "as member"

  let(:staff) { create(:staff_user) }

  describe "viewcount: metatag" do
    it "is ignored for non-staff users, in every form" do
      %w[viewcount -viewcount ~viewcount].each do |tag|
        tq = TagQuery.new("#{tag}:50")
        expect(tq[:view_count]).to be_nil
        expect(tq[:view_count_must_not]).to be_nil
        expect(tq[:view_count_should]).to be_nil
      end
    end

    it "is parsed for staff users" do
      CurrentUser.scoped(staff) do
        expect(TagQuery.new("viewcount:>=100")[:view_count]).to include([:gte, 100])
        expect(TagQuery.new("-viewcount:5")[:view_count_must_not]).to include([:eq, 5])
        expect(TagQuery.new("~viewcount:1..9")[:view_count_should]).to include([:between, 1, 9])
      end
    end
  end

  describe "order:viewcount" do
    let(:forms) do
      {
        "order:viewcount" => "viewcount",
        "order:viewcount_desc" => "viewcount",
        "order:viewcount_asc" => "viewcount_asc",
        "-order:viewcount" => "viewcount_asc",
      }
    end

    it "is ignored for non-staff users, in every form" do
      forms.each_key { |form| expect(TagQuery.new(form)[:order]).to be_nil, form }
    end

    it "does not disturb another order given in the same query" do
      expect(TagQuery.new("order:viewcount order:score")[:order]).to eq("score")
    end

    it "is honoured for staff users" do
      CurrentUser.scoped(staff) do
        forms.each { |form, order| expect(TagQuery.new(form)[:order]).to eq(order), form }
      end
    end
  end

  describe "autocomplete lists" do
    it "omit the staff-only entries for non-staff and anonymous users" do
      [CurrentUser.user, nil].each do |user|
        expect(TagQuery.autocomplete_metatags(user)).not_to include("viewcount")
        expect(TagQuery.autocomplete_order_metatags(user)).not_to include("viewcount", "viewcount_asc")
      end
    end

    it "include them for staff" do
      expect(TagQuery.autocomplete_metatags(staff)).to include("viewcount")
      expect(TagQuery.autocomplete_order_metatags(staff)).to include("viewcount", "viewcount_asc")
    end
  end
end
