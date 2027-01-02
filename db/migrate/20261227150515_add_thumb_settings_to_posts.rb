# frozen_string_literal: true

class AddThumbSettingsToPosts < ActiveRecord::Migration[8.1]
  def up
    add_column :posts, :thumb_settings, :jsonb
    update_change_seq(add: %w[thumb_settings])
  end

  def down
    update_change_seq(remove: %w[thumb_settings])
    remove_column :posts, :thumb_settings
  end
end
