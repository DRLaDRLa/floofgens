# frozen_string_literal: true

require "rails_helper"

RSpec.describe TakedownsHelper do
  describe "#takedown_source_link" do
    def href(markup)
      Nokogiri::HTML.fragment(markup).at_css("a")&.[]("href")
    end

    it "renders a placeholder for a nil source" do
      expect(helper.takedown_source_link(nil)).to include("(none)")
    end

    it "renders a placeholder for a blank source" do
      expect(helper.takedown_source_link("")).to include("(none)")
    end

    it "links http(s) sources as-is" do
      expect(href(helper.takedown_source_link("http://example.com"))).to eq("http://example.com")
      expect(href(helper.takedown_source_link("HTTPS://example.com"))).to eq("HTTPS://example.com")
    end

    it "prefixes bare domains with https://" do
      expect(href(helper.takedown_source_link("example.com/artist"))).to eq("https://example.com/artist")
    end

    it "only matches the scheme at the start of the string" do
      expect(href(helper.takedown_source_link("javascript:alert(1)//\nhttp://x"))).to start_with("https://javascript:")
    end
  end
end
