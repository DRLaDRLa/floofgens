# frozen_string_literal: true

module PostViews
  # A randomized program that does some simple and cheap interger arithmetic.
  # A JS version is loaded into the post page, it must send back the results of loading the program
  # to the view endpoint, and it will check that the results match by creating the equivalent Ruby
  # program. It's basically a proof of JS code execution capability to prevent easy view boting.
  class Program
    MASK = 0xFFFF_FFFF
    LENGTH = 8

    class Stream
      def initialize(key, material)
        @key = key
        @material = material
        @counter = 0
        @buffer = String.new(encoding: Encoding::BINARY)
      end

      def next_int(limit = 0)
        @buffer = OpenSSL::HMAC.digest("SHA256", @key, "#{@material}|#{@counter += 1}") if @buffer.bytesize < 4
        number = @buffer.slice!(0, 4).unpack1("N")
        if limit > 0
          number %= limit
        end
        number
      end
    end

    def self.build(key:, material:)
      stream = Stream.new(key, material)
      init = stream.next_int
      steps = Array.new(LENGTH) { random_step(stream) }
      new(init, steps)
    end

    def self.random_step(stream)
      case stream.next_int(5)
      when 0
        k = stream.next_int
        ["x=(x^#{k})>>>0;", ->(x) { x ^ k }]
      when 1
        k = stream.next_int
        ["x=(x+#{k})>>>0;", ->(x) { (x + k) & MASK }]
      when 2
        k = stream.next_int | 1
        ["x=Math.imul(x,#{k})>>>0;", ->(x) { (x * k) & MASK }]
      when 3
        r = 1 + stream.next_int(31)
        ["x=((x<<#{r})|(x>>>#{32 - r}))>>>0;", ->(x) { ((x << r) | (x >> (32 - r))) & MASK }]
      when 4
        r = 1 + stream.next_int(31)
        ["x=(x^(x>>>#{r}))>>>0;", ->(x) { x ^ (x >> r) }]
      end
    end

    def initialize(init, steps)
      @init = init
      @steps = steps
    end

    def run
      @steps.reduce(@init) { |x, (_js, fn)| fn.call(x) }
    end

    def to_js
      "var x=#{@init}>>>0;#{@steps.map(&:first).join}return x>>>0;"
    end
  end
end
