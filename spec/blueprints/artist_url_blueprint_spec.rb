# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArtistUrlBlueprint do
  include_context "as admin"

  let(:artist_url) { create(:artist_url) }
  let(:url_keys) { %w[id artist_id url normalized_url created_at updated_at is_active] }

  it "includes only the listed fields when the model is serialized directly" do
    expect(artist_url.as_json.keys).to match_array(url_keys)
  end

  it "adds the artist without its urls and notes in the with_artist view" do
    json = described_class.render_as_hash(artist_url, view: :with_artist).as_json
    expect(json.keys).to match_array(url_keys + %w[artist])
    expect(json["artist"].keys).to match_array(
      %w[id name creator_id is_active group_name created_at updated_at other_names linked_user_id is_locked],
    )
  end

  it "leaves out the artist if it no longer exists" do
    artist_url.update_columns(artist_id: 0)
    json = described_class.render_as_hash(artist_url.reload, view: :with_artist).as_json
    expect(json.keys).to match_array(url_keys)
  end
end
