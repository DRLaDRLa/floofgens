# frozen_string_literal: true

class PostViewCountsController < ApplicationController
  respond_to :html, :json

  def index
    @views = PostViewCount.search(search_params)
                          .paginate(params[:page], limit: params[:limit])

    respond_to do |format|
      format.html do
        @count_offset = (@views.current_page - 1) * @views.records_per_page
        @posts_by_id = Post.where(id: @views.map(&:post_id)).index_by(&:id)
        Post.preload_stats!(@posts_by_id.values)
      end
      format.json { render json: @views.as_json(only: %i[post_id total_views index_dirty]) }
    end
  end

  private

  def search_params
    permit_search_params %i[post_id]
  end
end
