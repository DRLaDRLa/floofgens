# frozen_string_literal: true

require "rails_helper"

RSpec.describe PwnedPasswords do
  let(:conn) { instance_double(Faraday::Connection) }
  let(:req) { Struct.new(:headers).new({}) }
  # SHA-1 of "password"
  let(:prefix) { "5BAA6" }
  let(:suffix) { "1E4C9B93F3F0682250B6CF8331B7EE68FD8" }

  before do
    allow(Faraday).to receive(:new).and_return(conn)
    allow(Danbooru.config.custom_configuration).to receive(:enable_pwned_password_check?).and_return(true)
  end

  def stub_response(body, status: 200)
    response = instance_double(Faraday::Response, body: body, status: status, success?: status == 200)
    allow(conn).to receive(:get).and_yield(req).and_return(response)
  end

  describe ".include?" do
    it "finds a leaked password, sending only the hash prefix" do
      stub_response("#{'0' * 35}:3\r\n#{suffix}:10\r\n")
      expect(described_class.include?("password")).to be(true)
      expect(conn).to have_received(:get).with("https://api.pwnedpasswords.com/range/#{prefix}")
    end

    it "returns false for a password that is not listed" do
      stub_response("#{'0' * 35}:3\r\n")
      expect(described_class.include?("password")).to be(false)
    end

    it "ignores padding rows" do
      stub_response("#{suffix}:0\r\n")
      expect(described_class.include?("password")).to be(false)
    end

    it "allows the password when the service fails" do
      stub_response("#{suffix}:10", status: 503)
      expect(described_class.include?("password")).to be(false)
      allow(conn).to receive(:get).and_raise(Faraday::TimeoutError)
      expect(described_class.include?("password")).to be(false)
    end

    it "makes no request when disabled" do
      allow(Danbooru.config.custom_configuration).to receive(:enable_pwned_password_check?).and_return(false)
      expect(described_class.include?("password")).to be(false)
      expect(Faraday).not_to have_received(:new)
    end
  end
end
