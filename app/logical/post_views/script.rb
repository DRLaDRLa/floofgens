# frozen_string_literal: true

require "digest"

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
end
