# frozen_string_literal: true

module PostViews
  # A tiny randomized program over a uint32 accumulator. The SAME step list is
  #   * emitted as JavaScript source for the browser to execute, and
  #   * executed in Ruby by the server to learn the expected answer.
  # Programs are derived deterministically from an HMAC stream, so the server never stores them:
  # it re-derives the program from (identifier, post_id, iat) when the answer comes back.
  #
  # Only 32-bit-safe operations are used, so JS (>>>0, Math.imul) and Ruby (& MASK) agree exactly.
  # Some steps read values that only a DOM-capable JS engine can produce (constants in every browser).
  class Program
    MASK = 0xFFFF_FFFF
    LENGTH = 8

    # [js expression, value it evaluates to in any real browser]
    PROBES = [
      ["document.nodeType", 9],
      ["document.documentElement.nodeType", 1],
      ["(window===window.window?1:0)", 1],
      ["parseInt((255).toString(36),10)", 73],
      ["['b','a','c'].sort().join('').charCodeAt(1)", 98],
      ["(0.1+0.2===0.3?1:0)", 0],
      ["'\\u00e9'.normalize('NFD').length", 2],
    ].freeze

    # Version-independent deterministic byte stream: HMAC(key, material|counter).
    class Stream
      def initialize(key, material)
        @key = key
        @material = material
        @counter = 0
        @buffer = String.new(encoding: Encoding::BINARY)
      end

      def u32
        @buffer = OpenSSL::HMAC.digest("SHA256", @key, "#{@material}|#{@counter += 1}") if @buffer.bytesize < 4
        @buffer.slice!(0, 4).unpack1("N")
      end

      def below(n) = u32 % n
    end

    def self.build(key:, material:)
      stream = Stream.new(key, material)
      init = stream.u32
      steps = Array.new(LENGTH) { |i| i.zero? ? probe_step(stream) : random_step(stream) }
      new(init, steps)
    end

    def self.random_step(s)
      case s.below(7)
      when 0
        k = s.u32
        ["x=(x^#{k})>>>0;", ->(x) { x ^ k }]
      when 1
        k = s.u32
        ["x=(x+#{k})>>>0;", ->(x) { (x + k) & MASK }]
      when 2
        k = s.u32 | 1
        ["x=Math.imul(x,#{k})>>>0;", ->(x) { (x * k) & MASK }]
      when 3
        r = 1 + s.below(31)
        ["x=((x<<#{r})|(x>>>#{32 - r}))>>>0;", ->(x) { ((x << r) | (x >> (32 - r))) & MASK }]
      when 4
        r = 1 + s.below(31)
        ["x=(x^(x>>>#{r}))>>>0;", ->(x) { x ^ (x >> r) }]
      else
        probe_step(s)
      end
    end

    def self.probe_step(s)
      expr, value = PROBES[s.below(PROBES.size)]
      ["x=(x+#{expr})>>>0;", ->(x) { (x + value) & MASK }]
    end

    def initialize(init, steps)
      @init = init
      @steps = steps
    end

    # Ruby evaluation: the expected answer.
    def run = @steps.reduce(@init) { |x, (_js, fn)| fn.call(x) }

    # Function BODY (no wrapper). Contains only integers and fixed tokens; never any user input.
    def to_js = "var x=#{@init}>>>0;#{@steps.map(&:first).join}return x>>>0;"
  end
end
