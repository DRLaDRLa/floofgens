# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViews do
  describe ".daily_salt" do
    it "is stable within a day and differs between days and purposes" do
      day = Date.new(2026, 12, 1)
      salt = described_class.daily_salt(day, "fingerprint")
      expect(described_class.daily_salt(day, "fingerprint")).to eq(salt)
      expect(described_class.daily_salt(day, "fingerprint")).not_to eq(described_class.daily_salt(day + 1, "fingerprint"))
      expect(described_class.daily_salt(day, "fingerprint")).not_to eq(described_class.daily_salt(day, "other"))
    end
  end

  describe ".create_key" do
    it "gives every purpose its own key" do
      expect(described_class.create_key("proof")).not_to eq(described_class.create_key("program"))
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
    let(:post_record) { instance_double(Post, id: 5, uploader_id: 9, uploader_ip_addr: IPAddr.new("5.6.7.8")) }
    let(:anonymous) { instance_double(User, is_logged_in?: false) }
    let(:member) { instance_double(User, is_logged_in?: true, id: 3) }
    let(:uploader) { instance_double(User, is_logged_in?: true, id: 9) }
    let(:user_agent) { "Mozilla/5.0" }
    let(:ip) { "1.2.3.4" }
    let(:request) { ActionDispatch::TestRequest.create("REQUEST_METHOD" => "GET", "REMOTE_ADDR" => ip, "HTTP_USER_AGENT" => user_agent) }

    before { allow(described_class).to receive_messages(enabled?: true, dwell_seconds: 2, challenge_max_age: 3600) }

    it "issues a challenge bound to the viewer's address when logged out" do
      issued = described_class.create_challenge(request, anonymous, post_record)
      expect(issued.uid).to be_nil

      answer = PostViews::Challenge.send(:program_for, "ip:1.2.3.4", 5, issued.iat).run.to_s
      result = PostViews::Challenge.verify(identifier: "ip:1.2.3.4", post_id: 5, iat: issued.iat, proof: issued.proof, answer: answer, now: Time.at(issued.iat).utc + 5)
      expect(result).to eq(:ok)
    end

    it "issues a challenge bound to the account, and reports its id, when logged in" do
      issued = described_class.create_challenge(request, member, post_record)
      expect(issued.uid).to eq(3)

      answer = PostViews::Challenge.send(:program_for, "user:3", 5, issued.iat).run.to_s
      result = PostViews::Challenge.verify(identifier: "user:3", post_id: 5, iat: issued.iat, proof: issued.proof, answer: answer, now: Time.at(issued.iat).utc + 5)
      expect(result).to eq(:ok)
    end

    it "issues nothing while the feature is disabled" do
      allow(described_class).to receive(:enabled?).and_return(false)
      expect(described_class.create_challenge(request, anonymous, post_record)).to be_nil
    end

    context "with a crawler's user agent" do
      let(:user_agent) { "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)" }

      it("issues nothing") { expect(described_class.create_challenge(request, anonymous, post_record)).to be_nil }
    end

    it "issues nothing to the uploader looking at their own post" do
      expect(described_class.create_challenge(request, uploader, post_record)).to be_nil
    end

    context "when a logged-out viewer is at the uploader's address" do
      let(:ip) { "5.6.7.8" }

      it("issues nothing") { expect(described_class.create_challenge(request, anonymous, post_record)).to be_nil }

      it "still counts a different logged-in account on that address" do
        expect(described_class.create_challenge(request, member, post_record)).not_to be_nil
      end
    end
  end
end
