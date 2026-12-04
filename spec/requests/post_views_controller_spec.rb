# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewsController do
  let(:post_number) { 1 }

  before do
    allow(PostViews).to receive_messages(enabled?: true, dwell_seconds: 2, challenge_max_age: 3600)
    allow(RateLimiter).to receive(:throttle!).and_return(false)
    allow(PostViews::Counter).to receive(:record)
  end

  # Redeems a challenge as the viewer `identifier` (a request spec's address is 127.0.0.1).
  def beacon(identifier: "ip:127.0.0.1", age: 5, headers: {}, **overrides)
    issued = PostViews::Challenge.create(identifier: identifier, post_id: post_number, now: Time.now.utc - age)
    answer = PostViews::Challenge.send(:program_for, identifier, post_number, issued.iat).run.to_s
    params = { iat: issued.iat, proof: issued.proof, answer: answer }.merge(overrides)
    post post_view_path(post_number), params: params, headers: headers, as: :json
  end

  describe "POST /posts/:post_id/view" do
    it "counts a valid anonymous view, without setting any cookie" do
      beacon
      expect(response).to have_http_status(:no_content)
      expect(PostViews::Counter).to have_received(:record).with(post_id: 1, identifier: "ip:127.0.0.1")
      expect(response.headers["Set-Cookie"]).to be_nil
    end

    it "counts a valid logged-in view under the user id" do
      beacon(identifier: "user:5", uid: 5)
      expect(response).to have_http_status(:no_content)
      expect(PostViews::Counter).to have_received(:record).with(post_id: 1, identifier: "user:5")
    end

    it "rejects a wrong answer" do
      beacon(answer: "1")
      expect(response).to have_http_status(:bad_request)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "rejects a proof issued to someone else" do
      beacon(identifier: "ip:9.9.9.9")
      expect(response).to have_http_status(:bad_request)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "rejects a user id claim the proof was not issued for" do
      beacon(uid: 5)
      expect(response).to have_http_status(:bad_request)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "rejects a malformed user id" do
      beacon(uid: "abc")
      expect(response).to have_http_status(:bad_request)
    end

    it "rejects a report that arrives faster than the dwell time" do
      beacon(age: 0)
      expect(response).to have_http_status(:bad_request)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "quietly ignores an expired report" do
      beacon(age: 3601)
      expect(response).to have_http_status(:no_content)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "quietly ignores crawlers" do
      beacon(headers: { "User-Agent" => "Mozilla/5.0 (compatible; Googlebot/2.1)" })
      expect(response).to have_http_status(:no_content)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "does nothing while the feature is disabled" do
      allow(PostViews).to receive(:enabled?).and_return(false)
      beacon
      expect(response).to have_http_status(:no_content)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "answers 429 when the address is over its limit" do
      allow(RateLimiter).to receive(:throttle!).and_return(true)
      beacon
      expect(response).to have_http_status(:too_many_requests)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "answers 429 when a verified user is over their own limit" do
      allow(RateLimiter).to receive(:throttle!).and_return(false, true)
      beacon(identifier: "user:5", uid: 5)
      expect(response).to have_http_status(:too_many_requests)
      expect(PostViews::Counter).not_to have_received(:record)
    end

    it "does not spend the user's limit on a proof that does not verify" do
      beacon(uid: 5)
      expect(RateLimiter).to have_received(:throttle!).once # the address only
    end
  end
end
