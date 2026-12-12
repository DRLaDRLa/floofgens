# frozen_string_literal: true

class PostViewCountsController < ApplicationController
  respond_to :html, :json
  before_action :staff_only

  def index
    @stats = PostViewCount.order(total_views: :desc, post_id: :desc)
                          .paginate(params[:page], limit: params[:limit])
    @count_offset = (@stats.current_page - 1) * @stats.records_per_page

    respond_to do |format|
      format.html
      format.json { render json: @stats.as_json(only: %i[post_id total_views index_dirty]) }
    end
  end
end
