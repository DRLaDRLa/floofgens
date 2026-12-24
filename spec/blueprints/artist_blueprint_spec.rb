# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArtistBlueprint do
  let(:user) { create(:user) }
  let(:artist) { CurrentUser.scoped(user) { create(:artist, creator: user, notes: "notes", url_string: "http://example.com/a") } }
  let(:model_keys) do
    %w[id name creator_id is_active group_name created_at updated_at other_names linked_user_id is_locked notes]
  end

  def render(view: :default)
    described_class.render_as_hash(artist, view: view).as_json
  end

  it "includes the urls" do
    expect(render.keys).to match_array(model_keys + %w[urls])
    expect(render["urls"]).to eq(artist.urls.map(&:as_json))
    expect(render["notes"]).to eq("notes")
  end

  it "adds domains in the with_domains view" do
    expect(render(view: :with_domains).keys).to match_array(model_keys + %w[urls domains])
  end

  it "leaves out the urls when the model is serialized directly" do
    expect(artist.as_json.keys).to match_array(model_keys)
  end
end
