# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostEventDecorator do
  describe "#format_description for thumb_settings_changed" do
    def description(settings)
      PostEvent.new(action: :thumb_settings_changed, extra_data: { "settings" => settings }).decorate.format_description
    end

    it "shows the new still timestamp" do
      expect(description({ "still_timestamp" => 65.5 })).to eq("Still timestamp: 01:05.5")
    end

    it "says when the still timestamp was removed" do
      expect(description({ "still_timestamp" => nil })).to eq("Still timestamp removed")
    end

    it "is empty when the still timestamp did not change" do
      expect(description({})).to eq("")
    end
  end
end
