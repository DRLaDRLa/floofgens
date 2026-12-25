# frozen_string_literal: true

class EditHistory < ApplicationRecord
  self.table_name = "edit_histories"
  belongs_to :versionable, polymorphic: true
  belongs_to :user

  TYPE_MAP = {
    comment: "Comment",
    forum: "ForumPost",
    blip: "Blip",
  }.freeze

  def serializable_hash(*)
    EditHistoryBlueprint.render_as_hash(self).as_json
  end

  module SearchMethods
    # Edits of destroyed forum posts are admin-only, since their category is no longer known.
    def visible(user)
      return all if user.is_admin?
      forum_post = ForumPost.visible(user).where("forum_posts.id = edit_histories.versionable_id")
      where.not(versionable_type: "ForumPost").or(where(forum_post.arel.exists))
    end

    def search(params)
      q = super

      q = q.attribute_matches(:body, params[:body_matches])
      q = q.attribute_matches(:subject, params[:subject_matches])

      if params[:versionable_type].present?
        q = q.where(versionable_type: params[:versionable_type])
      end

      if params[:versionable_id].present?
        q = q.where(versionable_id: params[:versionable_id])
      end

      q = q.where_user(:user_id, :editor, params)

      if params[:ip_addr].present?
        q = q.where("ip_addr <<= ?", params[:ip_addr])
      end

      q.apply_basic_order(params)
    end
  end

  extend SearchMethods
end
