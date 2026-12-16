# frozen_string_literal: true

module PostView
  class Challenge
    Data = Struct.new(:iat, :token, :js, :uid, :dwell, keyword_init: true)

    def self.create(identifier:, post_id:, now: Time.now.utc)
      iat = now.to_i
      Data.new(iat: iat, token: token_for(identifier, post_id, iat), js: program_js_expr_for(identifier, post_id, iat))
    end

    def self.verify(identifier:, post_id:, iat:, token:, answer:, now: Time.now.utc) # rubocop:disable Metrics/ParameterLists
      iat = Integer(iat.to_s, 10)
      post_id = Integer(post_id.to_s, 10)
      age = now.to_i - iat
      return :too_fast if age < min_age
      return :expired if age > PostView.challenge_max_age
      return :bad_token unless same?(token_for(identifier, post_id, iat), token)

      same?(program_answer_for(identifier, post_id, iat).to_s, answer) ? :ok : :bad_answer
    rescue ArgumentError, TypeError
      :malformed
    end

    private_class_method def self.token_for(identifier, post_id, iat)
      PostView.derive_key(token_key, identifier, post_id, iat)
    end

    private_class_method def self.program_js_expr_for(identifier, post_id, iat)
      Program.js_expr(key: program_key, material: [identifier, post_id, iat].join("|"))
    end

    private_class_method def self.program_answer_for(identifier, post_id, iat)
      Program.answer(key: program_key, material: [identifier, post_id, iat].join("|"))
    end

    private_class_method def self.same?(expected, given)
      ActiveSupport::SecurityUtils.secure_compare(expected, given.to_s)
    end

    private_class_method def self.min_age
      [PostView.dwell_seconds - 1, 0].max
    end

    private_class_method def self.token_key
      @token_key ||= PostView.create_key("token").freeze
    end

    private_class_method def self.program_key
      @program_key ||= PostView.create_key("program").freeze
    end
  end
end
