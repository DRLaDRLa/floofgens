# frozen_string_literal: true

class PostDailyViewsController < ApplicationController
  respond_to :html, :json

  def index
    today = PostView.today
    @day = parse_day(default: today)

    if search_params[:post_id].present?
      @views = PostDailyView.for_day_and_post_ranked(@day, search_params[:post_id])
      @using_calculated_ranks = true
    elsif search_params[:post_tags_match].present?
      @views = PostDailyView.for_day_ranked(@day)
      @using_calculated_ranks = true
    else
      @views = PostDailyView.where(viewed_on: @day)
      @using_calculated_ranks = false
    end
    @views = @views.search(search_params)
                   .paginate(params[:page], limit: params[:limit], max_count: PostView.max_rank, sequential: false)

    respond_to do |format|
      format.html do
        @has_next_day = @day < today
        @count_offset = (@views.current_page - 1) * @views.records_per_page
        @posts_by_id = Post.where(id: @views.map(&:post_id)).index_by(&:id)
        Post.preload_stats!(@posts_by_id.values)
      end
      format.json { render json: @views.as_json(only: [*(:rank if @using_calculated_ranks), :post_id, :viewed_on, :view_count]) }
    end
  end

  private

  def parse_day(default:)
    Date.parse(params[:day].to_s)
  rescue Date::Error
    default
  end

  def search_params
    permit_search_params %i[post_id post_tags_match]
  end
end
