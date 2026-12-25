# frozen_string_literal: true

require "rails_helper"

RSpec.describe MascotBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    mascot = build(:mascot, front_md5: "f" * 32, front_file_ext: "png")
    json = mascot.as_json
    expect(json.keys).to match_array(
      %w[
        id creator_id display_name md5 file_ext background_color artist_url artist_name
        active created_at updated_at available_on foreground_color is_layered front_md5
        front_file_ext url_path front_url_path
      ],
    )
    expect(json["url_path"]).to eq(mascot.url_path)
    expect(json["front_url_path"]).to eq(mascot.front_url_path)
  end
end
