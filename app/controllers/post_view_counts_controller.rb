# frozen_string_literal: true

class PostViewCountsController < ApplicationController
  respond_to :html, :json

  def index
    if search_params[:post_id].present?
      @views = PostViewCount.for_post_ranked(search_params[:post_id])
      @using_calculated_ranks = true
    elsif search_params[:post_tags_match].present?
      @views = PostViewCount.ranked
      @using_calculated_ranks = true
    else
      @views = PostViewCount.all
      @using_calculated_ranks = false
    end
    @views = @views.search(search_params)
                   .paginate(params[:page], limit: params[:limit], max_count: PostView.max_rank, sequential: false)

    respond_to do |format|
      format.html do
        @count_offset = (@views.current_page - 1) * @views.records_per_page
        @posts_by_id = Post.where(id: @views.map(&:post_id)).index_by(&:id)
        Post.preload_stats!(@posts_by_id.values)
      end
      format.json { render json: @views.as_json(only: [*(:rank if @using_calculated_ranks), :post_id, :total_views, :index_dirty]) }
    end
  end

  private

  def search_params
    permit_search_params %i[post_id post_tags_match]
  end
end
