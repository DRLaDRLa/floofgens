# frozen_string_literal: true

require "rails_helper"

RSpec.describe MetaSearchesController do
  include_context "as admin"

  # ---------------------------------------------------------------------------
  # GET /meta_searches/tags
  # ---------------------------------------------------------------------------

  describe "GET /meta_searches/tags" do
    it "shows no results without a search" do
      get meta_searches_tags_path
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.css(".tag-relationship-list")).to be_empty
    end

    it "lists the matching aliases and implications without sort links" do
      tag_alias = create(:tag_alias, antecedent_name: "meta_from", consequent_name: "meta_to")
      tag_implication = create(:tag_implication, antecedent_name: "meta_child", consequent_name: "meta_parent")

      get meta_searches_tags_path, params: { name: "meta_*" }
      expect(response).to have_http_status(:ok)

      page = response.parsed_body
      expect(page.css(".tag-relationship-list").size).to eq(2)
      expect(page.at_css("li#tag-alias-#{tag_alias.id} .trl-from").text).to include("meta_from")
      expect(page.at_css("li#tag-implication-#{tag_implication.id} .trl-to").text).to include("meta_parent")
      expect(page.css(".tag-relationship-list .index-sort-link")).to be_empty
      expect(page.css(".tag-relationship-list div.index-list-header").size).to eq(2)
    end
  end
end
