# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationHelper do
  describe "#link_to_ip" do
    def link(...)
      Nokogiri::HTML.fragment(helper.link_to_ip(...)).at_css("a")
    end

    it "only exposes the IP through data attributes" do
      node = link(IPAddr.new("1.2.3.4"))
      expect(node["data-ip"]).to eq("1.2.3.4")
      expect(node["data-url"]).to include("1.2.3.4")
      expect(node["href"]).to eq("#")
      expect(node.text).to match(/\A\h{6}-\h{4}\z/)
      expect(node["title"]).not_to include("1.2.3.4")
    end

    it "links the plain IP when unmasked" do
      node = link("1.2.3.4", mask: false)
      expect(node.text).to eq("1.2.3.4")
      expect(node["href"]).to include("1.2.3.4")
    end

    it "handles missing and malformed values" do
      expect(helper.link_to_ip(nil)).to eq("(none)")
      expect(link("garbage").text).to eq("(invalid)")
    end
  end

  describe "#masked_ip" do
    def halves(ip)
      helper.masked_ip(ip).split("-")
    end

    it "is the same for equal addresses" do
      expect(helper.masked_ip("1.2.3.4")).to eq(helper.masked_ip(IPAddr.new("::ffff:1.2.3.4")))
    end

    it "shares only the first half within a network", :aggregate_failures do
      [%w[1.2.3.4 1.2.3.5], %w[2001:db8::1 2001:db8::2]].each do |a, b|
        expect(halves(a).first).to eq(halves(b).first)
        expect(halves(a).last).not_to eq(halves(b).last)
      end
      expect(halves("1.2.3.4").first).not_to eq(halves("1.2.4.4").first)
      expect(halves("2001:db8::1").first).not_to eq(halves("2001:db8:0:1::1").first)
    end

    it "changes at midnight UTC, regardless of the viewer's time zone" do
      today = travel_to(Time.utc(2026, 1, 1, 12)) { helper.masked_ip("1.2.3.4") }
      late = travel_to(Time.utc(2026, 1, 1, 23)) { Time.use_zone("Tokyo") { helper.masked_ip("1.2.3.4") } }
      tomorrow = travel_to(Time.utc(2026, 1, 2)) { helper.masked_ip("1.2.3.4") }
      expect(late).to eq(today)
      expect(tomorrow).not_to eq(today)
    end
  end

  describe "#error_messages_for" do
    subject(:markup) { helper.error_messages_for(:artist) }

    context "when the instance variable is unset" do
      it { is_expected.to eq("") }
    end

    context "when the record has no errors" do
      before { assign(:artist, build(:artist)) }

      it { is_expected.to eq("") }
    end

    context "when the record has errors" do
      before do
        artist = Artist.new
        artist.errors.add(:name, "is invalid")
        assign(:artist, artist)
      end

      it "renders the wrapper markup" do
        expect(markup).to include('<div class="error-messages ui-state-error ui-corner-all">')
        expect(markup).to include("<strong>Error</strong>")
        expect(markup).to include("Name is invalid")
      end

      it "returns an html_safe string" do
        expect(markup).to be_html_safe
      end
    end

    context "when an error message contains HTML from user input" do
      let(:payload) { %(<style>*{display:none}</style><script>alert(1)</script>) }

      before do
        artist = Artist.new
        # Mirrors TagNameValidator, which interpolates the raw value into the message.
        artist.errors.add(:name, "'#{payload}' cannot contain asterisks ('*')")
        assign(:artist, artist)
      end

      it "escapes the injected markup rather than emitting it raw" do
        expect(markup).not_to include("<script>")
        expect(markup).not_to include("<style>")
        expect(markup).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
      end
    end
  end

  describe "#safe_new_session_path" do
    subject(:path) { helper.safe_new_session_path }

    context "when the current path is the sign-in page" do
      before do
        request = instance_double(ActionDispatch::Request, path: new_session_path, fullpath: new_session_path)
        allow(helper).to receive(:request).and_return(request)
      end

      it { is_expected.to eq(new_session_path) }
    end

    context "when the current path is not the sign-in page" do
      before do
        request = instance_double(ActionDispatch::Request, path: "/posts", fullpath: "/posts?search[tags]=test")
        allow(helper).to receive(:request).and_return(request)
      end

      it { is_expected.to eq(new_session_path(url: "/posts?search[tags]=test")) }
    end

    context "when the current path carries a password reset key" do
      before do
        request = instance_double(ActionDispatch::Request, path: "/maintenance/user/password_reset/edit", fullpath: "/maintenance/user/password_reset/edit?key=SECRET&uid=3")
        allow(helper).to receive(:request).and_return(request)
      end

      it { is_expected.to eq(new_session_path(url: "/maintenance/user/password_reset/edit?uid=3")) }
    end

    context "when the current path is longer than 2000 characters" do
      before do
        long_path = "/posts?search[tags]=#{'a' * 3000}"
        request = instance_double(ActionDispatch::Request, path: "/posts", fullpath: long_path)
        allow(helper).to receive(:request).and_return(request)
      end

      it "truncates the URL parameter to 2000 characters" do
        length = 2000 + new_session_path(url: "").length
        expect(path.length).to be <= length
      end
    end
  end
end
