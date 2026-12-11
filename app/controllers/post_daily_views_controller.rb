# frozen_string_literal: true

class PostDailyViewsController < ApplicationController
  respond_to :html, :json
  before_action :staff_only

  def index
    today = PostViews.today
    oldest = today - PostViews.ledger_retention_days

    @day = parse_clamped_day(today, oldest)
    @has_previous_day = @day > oldest
    @has_next_day = @day < today

    @views = PostDailyView.where(viewed_on: @day)
                          .order(view_count: :desc, post_id: :desc)
                          .paginate(params[:page], limit: params[:limit])
    @count_offset = (@views.current_page - 1) * @views.records_per_page

    respond_to do |format|
      format.html
      format.json { render json: @views.as_json(only: %i[post_id viewed_on view_count]) }
    end
  end

  private

  def parse_clamped_day(today, oldest)
    Date.parse(params[:day].to_s).clamp(oldest, today)
  rescue Date::Error
    today
  end
end
