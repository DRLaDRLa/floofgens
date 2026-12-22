# frozen_string_literal: true

class AddFrontImageToMascots < ActiveRecord::Migration[8.1]
  def change
    add_column :mascots, :front_md5, :string
    add_column :mascots, :front_file_ext, :string
  end
end
