# frozen_string_literal: true

# POST /posts/:post_id/view   { iat, proof, answer, uid? }
#
# Deliberately NOT an ApplicationController: its before_actions load the session from the database, track IPs,
# update api-key usage and (for logged-in users on non-GET requests) spend the user's API token bucket. None of
# that belongs on a beacon fired once per page view. Identity comes from the signed proof instead: the page echoes
# the viewer's user id as `uid` (anonymous viewers send none and are identified by IP), and the proof only verifies
# for the identifier the server issued it to.
#
# CSRF protection is skipped: a forged request cannot produce a valid proof, and requiring the token would force a
# session cookie onto anonymous visitors.
class PostViewsController < ActionController::Base
  skip_forgery_protection

  rescue_from(ActionDispatch::RemoteIp::IpSpoofAttackError) { head :bad_request }

  def create
    return head :no_content unless PostViews.enabled?

    ip = PostViews.normalize_ip(request.remote_ip)
    return head :bad_request if ip.nil?

    ip_key = PostViews.rate_key("ip:#{ip}")
    failures = RateLimiter.new("postview:fail:#{ip_key}", limit: PostViews.failures_per_minute, period: 1.minute)
    return too_many_requests if failures.throttled?
    return too_many_requests if RateLimiter.throttle!("postview:hit:#{ip_key}", limit: PostViews.hits_per_minute, period: 1.minute)
    return head :no_content unless PostViews::RequestFilter.countable?(request)

    uid = parse_uid
    return head :bad_request if uid == :invalid

    identifier = PostViews.identifier(uid: uid, ip: ip)
    result = PostViews::Challenge.new.verify(
      identifier: identifier, post_id: params[:post_id], iat: params[:iat], proof: params[:proof], answer: params[:answer],
    )

    case result
    when :ok
      # Only after the proof verified, so nobody can burn another user's budget by claiming their id.
      return too_many_requests if uid && RateLimiter.throttle!("postview:hit:#{PostViews.rate_key(identifier)}", limit: PostViews.hits_per_minute, period: 1.minute)

      PostViews::Counter.new.record(post_id: params[:post_id].to_i, identifier: identifier)
      head :no_content
    when :expired
      head :no_content # a legit tab that sat hidden for a long time; not an abuse signal
    else
      failures.hit!
      head :bad_request
    end
  end

  private

  # nil = anonymous, :invalid = garbage, Integer = claimed user id
  def parse_uid
    return nil if params[:uid].blank?

    Integer(params[:uid].to_s, 10)
  rescue ArgumentError
    :invalid
  end

  def too_many_requests
    response.headers["Retry-After"] = "60"
    head :too_many_requests
  end
end
