# frozen_string_literal: true

module PostViews
  # Redis side. ALL of this is disposable soft state:
  #   pv:hll:<yyyymmdd>:<post_id>  HyperLogLog of daily-salted viewer fingerprints
  #   pv:dirty:<yyyymmdd>          SET of post ids whose HLL changed since the last flush
  #   pv:budget:<yyyymmdd>         INT, HLLs created today (admission control)
  # Every key expires at end-of-day + grace, so at most ~one day of keys exists at any time.
  class Counter
    RECORD = Script.new(<<~LUA)
      -- KEYS: hll, dirty, budget   ARGV: fingerprint, expire_at, max_new, post_id
      if redis.call('EXISTS', KEYS[1]) == 0 then
        local created = redis.call('INCR', KEYS[3])
        if created == 1 then redis.call('EXPIREAT', KEYS[3], ARGV[2]) end
        if created > tonumber(ARGV[3]) then return -1 end -- budget exhausted: drop, never allocate
      end
      local added = redis.call('PFADD', KEYS[1], ARGV[1])
      redis.call('EXPIREAT', KEYS[1], ARGV[2])
      if added == 1 then
        redis.call('SADD', KEYS[2], ARGV[4])
        redis.call('EXPIREAT', KEYS[2], ARGV[2])
      end
      return added
    LUA

    # => :counted | :duplicate | :dropped | :error
    def record(post_id:, identifier:, date: PostViews.today)
      fingerprint = PostViews.digest(PostViews.daily_salt(date, "fingerprint"), post_id, identifier)
      result = PostViews.with_redis do |redis|
        RECORD.call(redis,
                    keys: [hll_key(date, post_id), dirty_key(date), budget_key(date)],
                    argv: [fingerprint, PostViews.day_expiry(date), PostViews.max_new_hll_per_day, post_id])
      end
      { 1 => :counted, 0 => :duplicate, -1 => :dropped }.fetch(result, :error)
    end

    # --- flusher side (raises on Redis errors so the job can retry) ---------------------------------

    # Atomically removes and returns up to `count` dirty post ids. A view arriving mid-flush re-adds its id.
    def drain_dirty(date, count: 1000)
      Array(PostViews.redis.spop(dirty_key(date), count)).map(&:to_i)
    end

    def requeue_dirty(date, ids)
      PostViews.redis.sadd(dirty_key(date), ids) if ids.any?
    end

    # { post_id => HLL estimate }. A missing/evicted HLL counts as 0 and is ignored by the monotonic flush.
    def estimates(date, ids)
      counts = PostViews.redis.pipelined { |pipe| ids.each { |id| pipe.pfcount(hll_key(date, id)) } }
      ids.zip(counts.map(&:to_i)).to_h
    end

    private

    def stamp(date) = date.strftime("%Y%m%d")
    def hll_key(date, post_id) = "pv:hll:#{stamp(date)}:#{post_id}"
    def dirty_key(date) = "pv:dirty:#{stamp(date)}"
    def budget_key(date) = "pv:budget:#{stamp(date)}"
  end
end
