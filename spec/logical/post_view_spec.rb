# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostView do
  include_context "as member"

  describe ".max_rank" do
    it "comes from the configuration" do
      allow(Danbooru.config.custom_configuration).to receive(:post_view_max_rank).and_return(1234)
      expect(described_class.max_rank).to eq(1234)
    end

    it "is a positive number the paginator can actually reach" do
      expect(described_class.max_rank).to be_positive
      expect(described_class.max_rank).to be <= Danbooru.config.max_numbered_pages * Danbooru.config.max_per_page
    end
  end

  describe ".daily_view_minimum_count" do
    it "comes from the configuration" do
      allow(Danbooru.config.custom_configuration).to receive(:post_daily_view_minimum_count).and_return(42)
      expect(described_class.daily_view_minimum_count).to eq(42)
    end
  end

  describe ".today" do
    it "is the current day in UTC" do
      travel_to(Time.utc(2026, 12, 1, 23, 59, 59)) { expect(described_class.today).to eq(Date.new(2026, 12, 1)) }
      travel_to(Time.utc(2026, 12, 2, 0, 0, 1)) { expect(described_class.today).to eq(Date.new(2026, 12, 2)) }
    end
  end

  describe ".create_key" do
    it "gives every purpose its own key" do
      expect(described_class.create_key("token")).not_to eq(described_class.create_key("program"))
    end
  end

  describe ".digest" do
    it "keeps the parts apart" do
      expect(described_class.derive_key("k", "user:7", 12)).not_to eq(described_class.derive_key("k", "user:71", 2))
    end
  end

  describe ".normalize_ip" do
    it "leaves IPv4 alone and unwraps IPv4-mapped IPv6" do
      expect(described_class.normalize_ip("1.2.3.4")).to eq("1.2.3.4")
      expect(described_class.normalize_ip("::ffff:1.2.3.4")).to eq("1.2.3.4")
    end

    it "collapses IPv6 to its /64" do
      expect(described_class.normalize_ip("2001:db8:1:2:3:4:5:6")).to eq("2001:db8:1:2::")
      expect(described_class.normalize_ip("2001:db8:1:2:ffff::1")).to eq("2001:db8:1:2::")
      expect(described_class.normalize_ip("2001:db8:1:3::1")).not_to eq("2001:db8:1:2::")
    end

    it "is nil for garbage" do
      expect(described_class.normalize_ip("not an ip")).to be_nil
      expect(described_class.normalize_ip(nil)).to be_nil
    end
  end

  describe ".create_challenge" do
    let(:post) { create(:post, uploader_ip_addr: IPAddr.new("5.6.7.8")) }
    let(:anonymous) { create(:anonymous_user) }
    let(:member) { create(:member_user) }
    let(:user_agent) { "Mozilla/5.0" }
    let(:ip) { "1.2.3.4" }
    let(:request) { ActionDispatch::TestRequest.create("REQUEST_METHOD" => "GET", "REMOTE_ADDR" => ip, "HTTP_USER_AGENT" => user_agent) }

    before { allow(described_class).to receive_messages(enabled?: true, dwell_seconds: 2, challenge_max_age: 3600) }

    it "issues a challenge bound to the viewer's address when logged out" do
      issued = described_class.create_challenge(request, anonymous, post)
      expect(issued.uid).to be_nil
      expect(issued.dwell).to eq(PostView.dwell_seconds)

      answer = PostView::Challenge.send(:program_answer_for, "ip:1.2.3.4", post.id, issued.iat).to_s
      result = PostView::Challenge.verify(identifier: "ip:1.2.3.4", post_id: post.id, iat: issued.iat, token: issued.token, answer: answer, now: Time.at(issued.iat).utc + 5)
      expect(result).to eq(:ok)
    end

    it "issues a challenge bound to the account, and reports its id, when logged in" do
      issued = described_class.create_challenge(request, member, post)
      expect(issued.uid).to eq(member.id)
      expect(issued.dwell).to eq(PostView.dwell_seconds)

      answer = PostView::Challenge.send(:program_answer_for, "user:#{member.id}", post.id, issued.iat).to_s
      result = PostView::Challenge.verify(identifier: "user:#{member.id}", post_id: post.id, iat: issued.iat, token: issued.token, answer: answer, now: Time.at(issued.iat).utc + 5)
      expect(result).to eq(:ok)
    end

    it "issues nothing while the feature is disabled" do
      allow(described_class).to receive(:enabled?).and_return(false)
      expect(described_class.create_challenge(request, anonymous, post)).to be_nil
    end

    context "with a crawler's user agent" do
      let(:user_agent) { "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)" }

      it("issues nothing") { expect(described_class.create_challenge(request, anonymous, post)).to be_nil }
    end

    it "issues nothing to the uploader looking at their own post" do
      expect(described_class.create_challenge(request, post.uploader, post)).to be_nil
    end

    it "issues nothing for a deleted post" do
      deleted_post = create(:deleted_post)
      expect(described_class.create_challenge(request, member, deleted_post)).to be_nil
    end

    it "issues a dwell that is 25% of a video post's duration" do
      video_post = create(:post, file_ext: "mp4", duration: 20.seconds)
      issued = described_class.create_challenge(request, anonymous, video_post)
      expect(issued.dwell).to eq(5.seconds)
    end

    it "issues a dwell that is 25% of a video post's duration but not less than the non-view dwell" do
      video_post = create(:post, file_ext: "mp4", duration: 4.seconds)
      issued = described_class.create_challenge(request, anonymous, video_post)
      expect(issued.dwell).to eq(PostView.dwell_seconds)
    end

    it "issues a dwell that is 25% of a video post's duration but not longer than a minute" do
      video_post = create(:post, file_ext: "mp4", duration: 20.minutes)
      issued = described_class.create_challenge(request, anonymous, video_post)
      expect(issued.dwell).to eq(60.seconds)
    end

    context "when a logged-out viewer is at the uploader's address" do
      let(:ip) { "5.6.7.8" }

      it("issues nothing") { expect(described_class.create_challenge(request, anonymous, post)).to be_nil }

      it "still counts a different logged-in account on that address" do
        expect(described_class.create_challenge(request, member, post)).not_to be_nil
      end
    end
  end
end
