# frozen_string_literal: true

require "ipaddr"
require "openssl"

# Count post views. Each post can get one view per logged-in user ID or anonymous use IP.
module PostView
  # Redis keys of a day outlive midnight UTC by this long so the flush job can finish them off.
  DAY_GRACE_SECONDS = 1.hour.to_i

  # Basic list of well known bot user agents, just to remove at least the most common false counts.
  WELL_KNOWN_BOTS = /
    Googlebot|AdsBot-Google|GoogleOther|Storebot-Google|Bingbot|msnbot|DuckDuckBot|Applebot|
    Baiduspider|YandexBot|Twitterbot|facebookexternalhit|facebot|ia_archiver|Slackbot|Discordbot|
    GPTBot|OAI-SearchBot|ClaudeBot|PerplexityBot|Google-Extended|Bytespider|
    TelegramBot|UptimeRobot|Pingdom|HeadlessChrome
  /xi

  module_function

  def enabled?
    Danbooru.config.post_view_redis_url.present?
  end

  def index_enabled?
    Danbooru.config.post_view_indexing_job_enabled?
  end

  def today
    Time.now.utc.to_date
  end

  def hits_per_minute
    Danbooru.config.post_view_hits_per_minute
  end

  def dwell_seconds
    Danbooru.config.post_view_dwell_seconds
  end

  def challenge_max_age
    Danbooru.config.post_view_challenge_max_age
  end

  def daily_view_minimum_count
    Danbooru.config.post_daily_view_minimum_count
  end

  def max_rank
    Danbooru.config.post_view_max_rank
  end

  # One client per process like Cache.redis
  def redis
    @redis ||= Redis.new(url: Danbooru.config.post_view_redis_url, connect_timeout: 0.1, read_timeout: 0.1, write_timeout: 0.1, reconnect_attempts: 0)
  end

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
    Rails.logger.warn("[PostView] redis unavailable, dropping views: #{error.class}")
  end

  def redis_memory_usage_str
    memory = redis.info("memory")
    "#{memory['used_memory_human']} / #{memory['maxmemory_human']}"
  end

  def create_key(label)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "post_view:#{label}")
  end

  def derive_key(key, *parts)
    OpenSSL::HMAC.hexdigest("SHA256", key, parts.join("|"))[0, 32]
  end

  def day_expiry(date)
    (date + 1).to_time(:utc).to_i + DAY_GRACE_SECONDS
  end

  def normalize_ip(raw)
    ip = UserIpTracker.normalize(raw)
    return nil if ip.nil?

    # Only the top 64 bits are guaranteed to be consistent per user
    ip.ipv6? ? ip.mask(64).to_s : ip.to_s
  end

  def identifier(uid:, ip:)
    return "user:#{uid}" if uid
    return "ip:#{ip}" if ip
    nil
  end

  def bot?(request)
    ua = request.user_agent.to_s
    ua.present? && ua.match?(WELL_KNOWN_BOTS)
  end

  def own_post?(post, uid, ip)
    return post.uploader_id == uid if uid

    ip.present? && post.uploader_ip_addr.present? && normalize_ip(post.uploader_ip_addr) == ip
  end

  private :bot?, :own_post?

  # Return data for a challenge if it looks like a request from a legitimite user, otherwise nil.
  def create_challenge(request, user, post)
    return nil unless enabled? && !post.is_deleted? && request.get? && request.format.html? && !bot?(request)

    uid = user&.is_logged_in? ? user.id : nil
    ip = normalize_ip(request.remote_ip)
    return nil if own_post?(post, uid, ip)

    identifier = identifier(uid: uid, ip: ip)
    return nil unless identifier

    Challenge.create(identifier: identifier, post_id: post.id).tap do |issued|
      issued.uid = uid
      # A video must be watched for 25% of its runtime to count as a view, but for longer
      # videos 1 minute is fine. This is just approximating watch time from post view time.
      issued.dwell = post.is_video? ? ((post.duration || 0) * 0.25).clamp(dwell_seconds, 1.minute.to_f) : dwell_seconds
    end
  end
end
