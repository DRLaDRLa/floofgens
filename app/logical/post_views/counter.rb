# frozen_string_literal: true

module PostViews
  # Minimal EVALSHA helper (falls back to EVAL, which also primes the script cache).
  class Script
    def initialize(source)
      @source = source.freeze
      @sha = Digest::SHA1.hexdigest(source)
    end

    def call(redis, keys:, argv:)
      argv = argv.map(&:to_s)
      redis.evalsha(@sha, keys: keys, argv: argv)
    rescue Redis::CommandError => e
      raise unless e.message.start_with?("NOSCRIPT")

      redis.eval(@source, keys: keys, argv: argv)
    end
  end

  # Redis is used to keep track of unique daily views. It's intended to be lightweight and
  # disposable, with the only impact being losing the daily views so far.
  #   pv:hll:<yyyymmdd>:<post_id>  HyperLogLog: daily viewer fingerprints
  #   pv:dirty:<yyyymmdd>          SET: post ids whose HLL changed since the last flush
  # Every key expires at midnight plus a grace period, so about one day of keys is stored.
  class Counter
    RECORD = Script.new(<<~LUA)
      -- KEYS: hll, dirty
      -- ARGV: fingerprint, expire_at, post_id
      local new_hll = false
      if redis.call('EXISTS', KEYS[1]) == 0 then
        new_hll = true
      end
      local added = redis.call('PFADD', KEYS[1], ARGV[1])
      if new_hll then
        redis.call('EXPIREAT', KEYS[1], ARGV[2])
      end
      if added == 1 then
        redis.call('SADD', KEYS[2], ARGV[3])
        redis.call('EXPIREAT', KEYS[2], ARGV[2])
      end
      return added
    LUA

    class << self
      def record(post_id:, identifier:, date: PostViews.today)
        fingerprint = PostViews.derive_key(PostViews.create_key("fingerprint"), post_id, identifier)
        result = PostViews.with_redis do |redis|
          RECORD.call(redis,
                      keys: [hll_key(date, post_id), dirty_key(date)],
                      argv: [fingerprint, PostViews.day_expiry(date), post_id])
        end
        { 1 => :counted, 0 => :duplicate, -1 => :dropped }.fetch(result, :error)
      end

      # Atomically removes and returns dirty post ids.
      def drain_dirty(date, count: 1000)
        Array(PostViews.redis.spop(dirty_key(date), count)).map(&:to_i)
      end

      def requeue_dirty(date, ids)
        PostViews.redis.sadd(dirty_key(date), ids) if ids.any?
      end

      # The HLL estimate for each id, in the same order as the ids.
      def estimates(date, ids)
        PostViews.redis.pipelined { |pipe| ids.each { |id| pipe.pfcount(hll_key(date, id)) } }
      end

      private

      def stamp(date)
        date.strftime("%Y%m%d")
      end

      def hll_key(date, post_id)
        "pv:hll:#{stamp(date)}:#{post_id}"
      end

      def dirty_key(date)
        "pv:dirty:#{stamp(date)}"
      end
    end
  end
end
