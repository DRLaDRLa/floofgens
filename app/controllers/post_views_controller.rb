# frozen_string_literal: true

# Deliberately *not* an ApplicationController since none of its features are needed here.
class PostViewsController < ActionController::Base # rubocop:disable Rails/ApplicationController
  # CSRF protection is skipped: a forged request cannot produce a valid token,
  # and requiring the token would force a session cookie onto anonymous users.
  skip_forgery_protection

  rescue_from(ActionDispatch::RemoteIp::IpSpoofAttackError) { head 400 }

  def create
    return head 204 unless PostView.enabled?

    ip = PostView.normalize_ip(request.remote_ip)
    return head 400 if ip.nil?

    return head 429 if RateLimiter.throttle!("post_view:ip:#{ip}", limit: PostView.hits_per_minute, period: 1.minute)
    return head 204 if PostView.bot?(request)

    uid = parse_user_id
    return head 400 if uid == :invalid

    identifier = PostView.identifier(uid: uid, ip: ip)
    result = PostView::Challenge.verify(
      identifier: identifier, post_id: params[:post_id], iat: params[:iat], token: params[:token], answer: params[:answer],
    )

    if result == :ok
      # Only after the token verified, to avoid misuse of another user's ID.
      # Requests are always throttled by IP, this is an additional one on the user ID.
      return head 429 if uid && RateLimiter.throttle!("post_view:user:#{uid}", limit: PostView.hits_per_minute, period: 1.minute)
      PostView::Counter.record(post_id: params[:post_id].to_i, identifier: identifier)
    elsif !Rails.env.production?
      return head 400
    end

    # In production always return 204 to leave them guessing.
    head 204
  end

  private

  # nil = anonymous, :invalid = garbage, Integer = claimed user id
  def parse_user_id
    return nil if params[:uid].blank?

    Integer(params[:uid].to_s, 10)
  rescue ArgumentError
    :invalid
  end
end
