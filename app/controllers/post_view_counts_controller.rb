# frozen_string_literal: true

class PostViewCountsController < ApplicationController
  respond_to :html, :json

  def index
    single_post_search = search_params[:post_id].present?
    if single_post_search
      @views = PostViewCount.for_post_ranked(search_params[:post_id])
      @using_calculated_ranks = true
      @rank_overflow = (@views.first&.rank || 0) > PostView.max_rank
    else
      @views = PostViewCount
      @using_calculated_ranks = false
      @rank_overflow = false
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
    permit_search_params %i[post_id]
  end
end
