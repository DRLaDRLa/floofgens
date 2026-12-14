# frozen_string_literal: true

# With fastupdate on, whichever write overflows a GIN pending list flushes it inline,
# which regularly pushes comment votes and creates past the statement timeout.
class DisableFastupdateOnCommentGinIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  INDEXES = %w[index_comments_on_body_tsv index_comments_on_lower_body_trgm].freeze

  def up
    INDEXES.each { |index| alter_index(index, "SET (fastupdate = off)") }

    # Turning fastupdate off doesn't flush entries already pending.
    Comment.without_timeout do
      INDEXES.each { |index| execute("SELECT gin_clean_pending_list('#{index}'::regclass)") }
    end
  end

  def down
    INDEXES.each { |index| alter_index(index, "RESET (fastupdate)") }
  end

  private

  # The strong index lock would queue every comments query behind slow readers; give up instead.
  def alter_index(index, clause)
    transaction do
      execute("SET LOCAL lock_timeout = '3s'")
      execute("ALTER INDEX #{index} #{clause}")
    end
  end
end
