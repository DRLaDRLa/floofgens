# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostPresenter do
  include_context "as admin"

  describe "#humanized_essential_tag_string" do
    def title_for(tag_string)
      create(:post, tag_string: tag_string).presenter.humanized_essential_tag_string
    end

    before do
      create(:artist_tag, name: "some_artist")
      create(:character_tag, name: "some_hero")
      create(:copyright_tag, name: "some_series")
      %w[fox wolf canine species_request].each { |name| create(:species_tag, name: name) }
    end

    it "names the species when there are no characters" do
      expect(title_for("fox wolf some_artist")).to eq("fox and wolf created by some artist")
    end

    it "leaves the species out when there is a character" do
      expect(title_for("fox some_hero some_series some_artist")).to eq("some hero (some series) created by some artist")
    end

    it "puts the copyright in parentheses after the species" do
      expect(title_for("fox some_series some_artist")).to eq("fox (some series) created by some artist")
    end

    it "starts with a bare copyright when nothing comes before it" do
      expect(title_for("some_series some_artist")).to eq("some series created by some artist")
    end

    it "drops species implied by a more specific one" do
      create(:active_tag_implication, antecedent_name: "fox", consequent_name: "canine")
      expect(title_for("fox canine some_artist")).to eq("fox created by some artist")
    end

    it "ignores species_request" do
      expect(title_for("species_request some_artist")).to eq("created by some artist")
    end

    it "strips qualifiers and caps the number of species" do
      %w[aaaa_(species) bbb cc d].each { |name| create(:species_tag, name: name) }
      expect(title_for("aaaa_(species) bbb cc d")).to eq("aaaa, bbb, cc, and others")
    end
  end
end
