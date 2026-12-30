# frozen_string_literal: true

class AddDeletionRequestedAtToUsers < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    User.without_timeout do
      add_column :users, :deletion_requested_at, :datetime, if_not_exists: true
      add_index :users, :deletion_requested_at, where: "deletion_requested_at IS NOT NULL", algorithm: :concurrently, if_not_exists: true
    end
  end

  def down
    remove_index :users, :deletion_requested_at, algorithm: :concurrently, if_exists: true
    remove_column :users, :deletion_requested_at, if_exists: true
  end
end
