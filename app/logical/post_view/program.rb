# frozen_string_literal: true

module PostView
  # A randomized program that does some simple and cheap interger arithmetic.
  # A JS version is loaded into the post page, it must send back the results of loading the program
  # to the view endpoint, and it will check that the results match by creating the equivalent Ruby
  # program. It's basically a proof of JS code execution capability to prevent easy view boting.
  class Program
    MASK = 0xFFFF_FFFF
    # 10^10 possible programs, so can't be simply enumerated.
    LENGTH = 10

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

    def self.js_expr(key:, material:)
      stream = Stream.new(key, material)
      js_expr = stream.next_int.to_s
      LENGTH.times { js_expr = random_js_step(stream, js_expr) }
      "return #{js_expr}>>>0;"
    end

    def self.answer(key:, material:)
      stream = Stream.new(key, material)
      x = stream.next_int
      LENGTH.times { x = random_ruby_step(stream, x) }
      x
    end

    # These two must be kept in sync. To prevent basic regex solutions, the JS is generated
    # as one long nested expression. For computing the answer in Ruby we can just treat it as
    # a simple list of steps.

    private_class_method def self.random_js_step(stream, expr)
      case stream.next_int(10)
      when 0
        k = stream.next_int
        "(((#{expr})^#{k})>>>0)"
      when 1
        k = stream.next_int
        "(((#{expr})+#{k})>>>0)"
      when 2
        k = stream.next_int | 1
        "(Math.imul((#{expr}),#{k})>>>0)"
      when 3
        r = 1 + stream.next_int(31)
        "((((x=#{expr})<<#{r})|(x>>>#{32 - r}))>>>0)"
      when 4
        r = 1 + stream.next_int(31)
        "(((x=#{expr})^(x>>>#{r}))>>>0)"
      when 5
        k = stream.next_int
        "((~(#{expr})^#{k})>>>0)"
      when 6
        k = stream.next_int
        "((~(#{expr})+#{k})>>>0)"
      when 7
        k = stream.next_int | 1
        "(Math.imul(~(#{expr}),#{k})>>>0)"
      when 8
        r = 1 + stream.next_int(31)
        "(((~(x=#{expr})<<#{r})|(x>>>#{32 - r}))>>>0)"
      when 9
        r = 1 + stream.next_int(31)
        "((~(x=#{expr})^(x>>>#{r}))>>>0)"
      end
    end

    private_class_method def self.random_ruby_step(stream, x) # rubocop:disable Naming/MethodParameterName
      case stream.next_int(10)
      when 0
        k = stream.next_int
        x ^ k
      when 1
        k = stream.next_int
        (x + k) & MASK
      when 2
        k = stream.next_int | 1
        (x * k) & MASK
      when 3
        r = 1 + stream.next_int(31)
        ((x << r) | (x >> (32 - r))) & MASK
      when 4
        r = 1 + stream.next_int(31)
        x ^ (x >> r)
      when 5
        k = stream.next_int
        (~x ^ k) & MASK
      when 6
        k = stream.next_int
        (~x + k) & MASK
      when 7
        k = stream.next_int | 1
        (~x * k) & MASK
      when 8
        r = 1 + stream.next_int(31)
        ((~x << r) | (x >> (32 - r))) & MASK
      when 9
        r = 1 + stream.next_int(31)
        (~x ^ (x >> r)) & MASK
      end
    end
  end
end
