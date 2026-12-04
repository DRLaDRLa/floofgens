# frozen_string_literal: true

module PostViews
  class Challenge
    Data = Struct.new(:iat, :proof, :js, :uid, keyword_init: true)

    def self.create(identifier:, post_id:, now: Time.now.utc)
      iat = now.to_i
      Data.new(iat: iat, proof: proof_for(identifier, post_id, iat), js: program_for(identifier, post_id, iat).to_js)
    end

    def self.verify(identifier:, post_id:, iat:, proof:, answer:, now: Time.now.utc) # rubocop:disable Metrics/ParameterLists
      iat = Integer(iat.to_s, 10)
      post_id = Integer(post_id.to_s, 10)
      age = now.to_i - iat
      return :too_fast if age < min_age
      return :expired if age > PostViews.challenge_max_age
      return :bad_proof unless same?(proof_for(identifier, post_id, iat), proof)

      same?(program_for(identifier, post_id, iat).run.to_s, answer) ? :ok : :bad_answer
    rescue ArgumentError, TypeError
      :malformed
    end

    private_class_method def self.proof_for(identifier, post_id, iat)
      PostViews.derive_key(proof_key, identifier, post_id, iat)
    end

    private_class_method def self.program_for(identifier, post_id, iat)
      Program.build(key: program_key, material: [identifier, post_id, iat].join("|"))
    end

    private_class_method def self.same?(expected, given)
      ActiveSupport::SecurityUtils.secure_compare(expected, given.to_s)
    end

    private_class_method def self.min_age
      [PostViews.dwell_seconds - 1, 0].max
    end

    private_class_method def self.proof_key
      @proof_key ||= PostViews.create_key("proof").freeze
    end

    private_class_method def self.program_key
      @program_key ||= PostViews.create_key("program").freeze
    end
  end
end
