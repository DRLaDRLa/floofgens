# frozen_string_literal: true

class TagTypeVersion < ApplicationRecord
  belongs_to :tag
  belongs_to_creator

  module SearchMethods
    def search(params)
      q = super.includes(:creator, :tag)

      if params[:tag].present?
        tag = Tag.find_by_normalized_name(params[:tag]) # rubocop:disable Rails/DynamicFindBy
        q = q.where(tag: tag)
      end

      q = q.where_user(:creator_id, :user, params)

      q.order(id: :desc)
    end
  end

  def serializable_hash(*)
    TagTypeVersionBlueprint.render_as_hash(self).as_json
  end

  extend SearchMethods
end
