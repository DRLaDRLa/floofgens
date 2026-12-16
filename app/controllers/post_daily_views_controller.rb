# frozen_string_literal: true

class PostDailyViewsController < ApplicationController
  respond_to :html, :json

  def index
    today = PostView.today
    @day = parse_day(default: today)

    @views = PostDailyView.where(viewed_on: @day).search(search_params)
                          .paginate(params[:page], limit: params[:limit])

    respond_to do |format|
      format.html do
        @has_next_day = @day < today
        @count_offset = (@views.current_page - 1) * @views.records_per_page
        @posts_by_id = Post.where(id: @views.map(&:post_id)).index_by(&:id)
        Post.preload_stats!(@posts_by_id.values)
      end
      format.json { render json: @views.as_json(only: %i[post_id viewed_on view_count]) }
    end
  end

  private

  def parse_day(default:)
    Date.parse(params[:day].to_s)
  rescue Date::Error
    default
  end

  def search_params
    permit_search_params %i[post_id]
  end
end
