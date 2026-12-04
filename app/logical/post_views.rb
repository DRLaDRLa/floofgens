# frozen_string_literal: true

require "ipaddr"
require "openssl"

# Privacy-preserving unique-viewer-per-day counters.
# A "view" = one unique viewer (user id, or IP /64 for anonymous) on one post on one UTC day.
# No (post, user) or (post, ip) log exists anywhere. Disabled unless Danbooru.config.post_views_redis_url is set.
module PostViews
  DAY_GRACE_SECONDS = 2.hours.to_i # keep a day's keys this long after midnight UTC, for the final flush
  LEDGER_RETENTION_DAYS = 14

  module_function

  def enabled? = Danbooru.config.post_views_redis_url.present?

  def today = Time.now.utc.to_date

  def max_new_hll_per_day = Danbooru.config.post_views_max_new_hll_per_day.to_i
  def hits_per_minute = Danbooru.config.post_views_hits_per_minute.to_i
  def failures_per_minute = Danbooru.config.post_views_failures_per_minute.to_i

  # One client per process, like Cache.redis (pitchfork forks a process per worker; redis-rb is thread safe for Sidekiq).
  def redis
    @redis ||= Redis.new(url: Danbooru.config.post_views_redis_url, connect_timeout: 0.1, read_timeout: 0.1, write_timeout: 0.1, reconnect_attempts: 0)
  end

  # Request path: never raises, never slows the caller. Returns nil when disabled or Redis is unavailable.
  def with_redis
    return nil unless enabled?

    yield redis
  rescue Redis::BaseError => e
    log_redis_failure(e)
    nil
  end

  def log_redis_failure(error)
    now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    return if @last_logged && now - @last_logged < 30

    @last_logged = now
    Rails.logger.warn("[PostViews] redis unavailable, dropping views: #{error.class}")
  end

  # --- hashing (everything derived from secret_key_base; nothing stored) --------------------------

  def key_for(label) = Rails.application.key_generator.generate_key("post_views/#{label}", 32)

  # Per-day, per-purpose salt. Derived rather than stored, so Redis eviction can never rotate it mid-day.
  def daily_salt(date, purpose) = OpenSSL::HMAC.digest("SHA256", key_for("salt/#{purpose}"), date.iso8601)

  def digest(key, *parts) = OpenSSL::HMAC.hexdigest("SHA256", key, parts.join("|"))[0, 32]

  # Stable-for-a-day opaque id for rate-limit keys, so no raw IP lands in the cache.
  def rate_key(identifier) = digest(daily_salt(today, "ratelimit"), identifier)

  def day_expiry(date) = (date + 1).to_time(:utc).to_i + DAY_GRACE_SECONDS

  # IPv6 collapses to its /64 so one subscriber can't mint 2^64 "unique" viewers.
  def normalize_ip(raw)
    ip = IPAddr.new(raw.to_s).native
    ip.ipv6? ? ip.mask(64).to_s : ip.to_s
  rescue IPAddr::Error
    nil
  end

  def identifier(uid:, ip:)
    return "u:#{uid}" if uid
    return "ip:#{ip}" if ip

    nil
  end

  # Called from posts#show / show_seq once the post is known to be visible. nil = don't count this request.
  def issue_for(request, user, post_id)
    return nil unless enabled? && request.get? && request.format.html? && RequestFilter.countable?(request)

    uid = user&.is_logged_in? ? user.id : nil
    identifier = identifier(uid: uid, ip: normalize_ip(request.remote_ip))
    return nil unless identifier

    Challenge.new.issue(identifier: identifier, post_id: post_id).tap { |issued| issued.uid = uid }
  end
end
