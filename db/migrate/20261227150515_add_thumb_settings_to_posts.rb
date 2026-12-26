# frozen_string_literal: true

class AddThumbSettingsToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :thumb_settings, :jsonb
  end
end
