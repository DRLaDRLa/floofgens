# frozen_string_literal: true

module PostViews
  # Stateless challenge. Issued when the post page renders, redeemed by POST /posts/:id/view.
  #
  #   proof  = HMAC(secret, identifier | post_id | iat)    -> binds the request to ONE viewer + ONE post + ONE moment
  #   answer = Program(secret, identifier, post_id, iat)   -> proves a JS engine actually ran the issued program
  #
  # The server recomputes both from the *request's own* identifier, the URL's post_id and the echoed iat,
  # so a proof copied to another post, another viewer or another time simply doesn't verify.
  class Challenge
    MIN_AGE = 3     # seconds; client dwell is ~4s, so anything faster is a script
    MAX_AGE = 3600  # a visible tab can sit for a while before the dwell completes

    Issued = Struct.new(:iat, :proof, :js, :uid, keyword_init: true) # uid: echoed by the client so the beacon needs no session lookup

    def initialize(proof_key: PostViews.key_for("proof"), program_key: PostViews.key_for("program"))
      @proof_key = proof_key
      @program_key = program_key
    end

    def issue(identifier:, post_id:, now: Time.now.utc)
      iat = now.to_i
      Issued.new(iat: iat, proof: proof_for(identifier, post_id, iat), js: program_for(identifier, post_id, iat).to_js)
    end

    # => :ok | :too_fast | :expired | :bad_proof | :bad_answer | :malformed
    def verify(identifier:, post_id:, iat:, proof:, answer:, now: Time.now.utc)
      iat = Integer(iat.to_s, 10)
      post_id = Integer(post_id.to_s, 10)
      age = now.to_i - iat
      return :too_fast if age < MIN_AGE
      return :expired if age > MAX_AGE
      return :bad_proof unless same?(proof_for(identifier, post_id, iat), proof)

      same?(program_for(identifier, post_id, iat).run.to_s, answer) ? :ok : :bad_answer
    rescue ArgumentError, TypeError
      :malformed
    end

    private

    def proof_for(identifier, post_id, iat) = PostViews.digest(@proof_key, identifier, post_id, iat)

    def program_for(identifier, post_id, iat)
      Program.build(key: @program_key, material: [identifier, post_id, iat].join("|"))
    end

    def same?(expected, given) = ActiveSupport::SecurityUtils.secure_compare(expected, given.to_s)
  end
end
