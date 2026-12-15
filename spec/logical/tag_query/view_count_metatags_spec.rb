# frozen_string_literal: true

require "rails_helper"

RSpec.describe TagQuery, type: :model do
  describe "viewcount: metatag" do
    it "is parsed" do
      expect(TagQuery.new("viewcount:>=100")[:view_count]).to include([:gte, 100])
      expect(TagQuery.new("-viewcount:5")[:view_count_must_not]).to include([:eq, 5])
      expect(TagQuery.new("~viewcount:1..9")[:view_count_should]).to include([:between, 1, 9])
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

    it "is parsed" do
      forms.each { |form, order| expect(TagQuery.new(form)[:order]).to eq(order), form }
    end
  end
end
