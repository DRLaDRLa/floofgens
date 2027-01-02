# frozen_string_literal: true

class PostsController < ApplicationController
  include JsonResponseHelper

  before_action :member_only, except: %i[show show_seq index random count]
  before_action :admin_only, only: [:update_iqdb]
  before_action -> { check_lockdown(:uploads) }, except: %i[index show show_seq random count]
  before_action -> { check_lockdown(:notes) }, only: %i[copy_notes]
  respond_to :html, :json

  def index
    params[:md5] = nil unless params[:md5].is_a?(String)
    if params[:md5].present?
      @post = Post.find_by!(md5: params[:md5])
      respond_with(@post) do |format|
        format.html { redirect_to post_path(@post) }
        format.json do
          pick_json_format(@post, mode: params[:mode], collection: false)
        end
      end
    else
      @tag_query = tag_query
      unless @tag_query.is_a?(String)
        @tag_query = ""
        render_expected_error(400, "Invalid tags parameter")
        return
      end

      @post_set = PostSets::Post.new(@tag_query, params[:page], limit: params[:limit], random: params[:random])
      @posts = @post_set.posts

      # Page 1 only ("b123" cursor pages would .to_i to 0); skip clicks from the rising list itself
      if @tag_query.present? && (params[:page].blank? || params[:page] == "1") && params[:ref] != "rising"
        SearchTrendHourly.record_query!(@tag_query, ip: request.remote_ip)
      end

      @query = @tag_query.blank? ? [] : @tag_query.strip.split(/ /, 2).compact_blank
      if @query.length == 1
        @wiki_page = WikiPage.titled(@query[0])

        # redirect?
        if @wiki_page.present? && @wiki_page.parent.present?
          @wiki_page = WikiPage.titled(@wiki_page.parent)
        end

        @wiki_text = @wiki_page.present? ? @wiki_page.body : ""
        if @wiki_text.present?
          @wiki_text = WikiPage.strip_includes(@wiki_text).gsub(/thumb #\d+ ?/, "").strip.truncate(512)
        end
      end

      respond_with(@posts) do |format|
        format.json do
          pick_json_format(@post_set.api_posts, mode: params[:mode])
        end
        format.atom do
          @post_set.fill_tag_types(@posts)
          species = @posts.flat_map { |post| post.typed_tags(TagCategory::MAPPING["species"]) }.uniq
          implied_tags = TagImplication.descendants_with_originals(species)
          @posts.each { |post| post.presenter.implied_tags = implied_tags }
        end
      end
    end
  end

  def count
    query = tag_query
    unless query.is_a?(String)
      render_expected_error(400, "Invalid tags parameter", format: :json)
      return
    end

    max_count = (Danbooru.config.max_numbered_pages * Danbooru.config.max_per_page) + 1
    search = Post.tag_match(query)
    total = search.count_only(max_count: max_count)
    render json: { count: total, capped: search.count_capped? }
  end

  def show
    @post = Post.includes(:uploader, :approver).find(params[:id])

    raise User::PrivilegeError, "Post unavailable" unless Security::Lockdown.post_visible?(@post, CurrentUser.user)
    @view_challenge = PostView.create_challenge(request, CurrentUser.user, @post)

    # Parse params
    @current_set_id = params[:post_set_id].to_i if params[:post_set_id].is_a?(String)
    @current_pool_id = params[:pool_id].to_i if params[:pool_id].is_a?(String)

    include_deleted = @post.is_deleted? || (@post.parent_id.present? && @post.parent.is_deleted?) || CurrentUser.is_approver?
    @parent_post_set = PostSets::PostRelationship.new(@post.parent_id, include_deleted: include_deleted, want_parent: true)
    @children_post_set = PostSets::PostRelationship.new(@post.id, include_deleted: include_deleted, want_parent: false)

    @has_samples = @post.is_image? || @post.video_sample_list[:has]

    if request.format.html? && @post.comment_count > 0
      @comments = @post.comments.above_threshold.includes(:creator, :updater).to_a
      Comment.preload_vote_by!(@comments, CurrentUser.id) unless CurrentUser.user&.is_logged_out?
    else
      @comments = Comment.none
    end

    respond_with(@post) do |format|
      format.json do
        pick_json_format(@post, mode: params[:mode], collection: false)
      end
    end
  end

  def show_seq
    @post = PostSearchContext.new(params).post

    raise User::PrivilegeError, "Post unavailable" unless Security::Lockdown.post_visible?(@post, CurrentUser.user)
    @view_challenge = PostView.create_challenge(request, CurrentUser.user, @post)

    # Parse params
    params[:post_set_id] = params[:post_set_id].is_a?(String) ? params[:post_set_id].to_i : nil
    params[:pool_id] = params[:pool_id].is_a?(String) ? params[:pool_id].to_i : nil

    include_deleted = @post.is_deleted? || (@post.parent_id.present? && @post.parent.is_deleted?) || CurrentUser.is_approver?
    @parent_post_set = PostSets::PostRelationship.new(@post.parent_id, include_deleted: include_deleted, want_parent: true)
    @children_post_set = PostSets::PostRelationship.new(@post.id, include_deleted: include_deleted, want_parent: false)

    if request.format.html? && @post.comment_count > 0
      @comments = @post.comments.above_threshold.includes(:creator, :updater).to_a
      Comment.preload_vote_by!(@comments, CurrentUser.id) unless CurrentUser.user&.is_logged_out?
    else
      @comments = Comment.none
    end

    @fixup_post_url = true

    respond_with(@post) do |format|
      format.html { render "posts/show" }
      format.json do
        pick_json_format(@post, mode: params[:mode], collection: false)
      end
    end
  end

  def update
    @post = Post.find(params[:id])
    ensure_can_edit(@post)

    pparams = post_params
    pparams.delete(:tag_string) if pparams[:tag_string_diff].present?
    pparams.delete(:source) if pparams[:source_diff].present?
    saved = @post.update(pparams)
    @post.queue_tag_vandalism_check if saved
    respond_with_post_after_update(@post, saved: saved)
  end

  def revert
    @post = Post.find(params[:id])
    ensure_can_edit(@post)
    @version = @post.versions.find(params[:version_id])
    raise User::PrivilegeError unless @version.details_visible?

    @post.revert_to!(@version)
    @post.queue_tag_vandalism_check

    respond_with(@post, &:js)
  rescue ActiveRecord::RecordInvalid => e
    render_expected_error(422, e.record.errors.full_messages.join("; "))
  end

  def copy_notes
    @post = Post.find(params[:id])
    ensure_can_edit(@post)
    @other_post = Post.find(params[:other_post_id].to_i)
    @post.copy_notes_to(@other_post)

    if @post.errors.any?
      render_validation_error(@post, status: 400, reason: @post.errors.full_messages.join("; "))
    else
      head 204
    end
  end

  def random
    tags = params[:tags] || ""
    @post = Post.tag_match("#{tags} order:random").limit(1).first
    raise ActiveRecord::RecordNotFound if @post.nil?
    respond_with(@post) do |format|
      format.html { redirect_to post_path(@post, q: params[:tags]) }
      format.json do
        pick_json_format(@post, mode: params[:mode], collection: false)
      end
    end
  end

  def mark_as_translated
    @post = Post.find(params[:id])
    ensure_can_edit(@post)
    saved = @post.mark_as_translated(params[:post])
    respond_with_post_after_update(@post, saved: saved)
  end

  def update_iqdb
    @post = Post.find(params[:id])
    @post.update_iqdb_async
    respond_with_post_after_update(@post)
  end

  def thumb_settings
    return access_denied unless CurrentUser.can_edit_thumb_settings?

    rate_limiter = RateLimiter.new("post_thumb_settings:#{CurrentUser.id}", limit: 4, period: 1.minute)
    if !CurrentUser.is_staff? && rate_limiter.throttled?
      message = "You have reached the limit of thumbnail changes you can make within one minute."
      return render_expected_error(429, message) if request.format.json?
      flash[:alert] = message
      return head 204
    end

    @post = ::Post.find(params[:id])

    return access_denied unless @post.thumb_settings_editable_by?(CurrentUser.user)

    unless @post.is_video?
      message = "Thumbnails settings can only be changed on videos."
      return render_expected_error(422, message) if request.format.json?
      flash[:alert] = message
      return head 204
    end

    thumb_settings_params = new_thumb_settings_params
    changed_settings = {}

    if thumb_settings_params.key?(:still_timestamp)
      still_timestamp = thumb_settings_params[:still_timestamp]
      if still_timestamp.blank?
        old_timestamp = @post.still_timestamp
        @post.still_timestamp = nil
        unless old_timestamp.nil?
          changed_settings[:still_timestamp] = nil
        end
      elsif (new_timestamp = helpers.parse_video_timestamp(still_timestamp))
        old_timestamp = @post.still_timestamp
        @post.still_timestamp = new_timestamp
        # Read again for clamped value
        new_timestamp = @post.still_timestamp
        # Compared in whole milliseconds: 1.001 - 1.0 is slightly less than 0.001 as a float
        if old_timestamp.nil? || new_timestamp.to_f.round(3) != old_timestamp.to_f.round(3)
          changed_settings[:still_timestamp] = new_timestamp
        end
      else
        message = "Invalid timestamp format."
        return render_expected_error(422, message) if request.format.json?
        flash[:alert] = message
        return head 204
      end
    end

    if changed_settings.empty?
      return head 204
    end

    rate_limiter.hit!

    @post.save!
    @post.regenerate_image_samples!

    PostEvent.add(@post.id, CurrentUser.user, :thumb_settings_changed, { settings: changed_settings })

    respond_with(@post)
  end

  private

  def tag_query
    return params[:tags] if params[:tags].present?
    return "" unless params[:post].is_a?(ActionController::Parameters)
    params[:post][:tags].presence || ""
  end

  # A saved post can still have errors, from pool and set metatags that failed after the save.
  def respond_with_post_after_update(post, saved: true)
    respond_with(post) do |format| # rubocop:disable Metrics/BlockLength
      format.html do # rubocop:disable Metrics/BlockLength
        if post.warnings.any?
          warnings = post.warnings.full_messages.join(".\n \n")
          if warnings.length > 45_000
            Dmail.create_automated({
              to_id: CurrentUser.id,
              title: "Post update notices for post ##{post.id}",
              body: "While editing post ##{post.id} some notices were generated. Please review them below:\n\n#{warnings[0..45_000]}",
            })
            flash[:notice] = "What the heck did you even do to this poor post? That generated way too many warnings. But you get a dmail with most of them anyways"
          elsif warnings.length > 1500
            Dmail.create_automated({
              to_id: CurrentUser.id,
              title: "Post update notices for post ##{post.id}",
              body: "While editing post ##{post.id} some notices were generated. Please review them below:\n\n#{warnings}",
            })
            flash[:notice] = "This edit created a LOT of notices. They have been dmailed to you. Please review them"
          else
            flash[:notice] = warnings
          end
        end

        if post.errors.any?
          @message = post.errors.full_messages.join("; ")
          if flash[:notice].present?
            flash[:notice] += "\n\n#{@message}"
          else
            flash[:notice] = @message
          end
        end
        response_params = { q: params[:tags_query], pool_id: params[:pool_id], post_set_id: params[:post_set_id] }
        response_params.compact_blank!
        redirect_to post_path(post, response_params)
      end

      format.json do
        next render_validation_error(post) unless saved
        pick_json_format(post, mode: params[:mode], collection: false)
      end
    end
  end

  def ensure_can_edit(_post)
    can_edit = CurrentUser.can_post_edit_with_reason
    raise User::PrivilegeError, "Updater #{User.throttle_reason(can_edit)}" unless can_edit == true
  end

  def post_params
    permitted_params = %i[
      tag_string old_tag_string
      tag_string_diff source_diff
      parent_id old_parent_id
      source old_source
      description old_description
      rating old_rating
      edit_reason
    ]
    permitted_params += %i[is_rating_locked] if CurrentUser.is_privileged?
    permitted_params += %i[is_note_locked bg_color] if CurrentUser.is_staff?
    permitted_params += %i[is_comment_locked] if CurrentUser.is_moderator?
    permitted_params += %i[is_status_locked is_comment_disabled locked_tags hide_from_anonymous hide_from_search_engines hide_favorites_list] if CurrentUser.is_admin?

    params.require(:post).permit(permitted_params)
  end

  def new_thumb_settings_params
    params.require(:thumb_settings)
          .permit(%i[still_timestamp])
  end
end
