# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::User::DeletionMailer do
  include_context "as admin"

  describe "#deletion_scheduled" do
    let(:user) { create(:user) }

    it "tells the user and links to the cancel page" do
      mail = described_class.deletion_scheduled(user)
      expect(mail.to).to include(user.email)
      expect(mail.subject).to include("Account Deletion Scheduled")
      expect(mail.body.encoded).to include("/maintenance/user/deletion")
    end

    it "builds no recipient when user has no email" do
      allow(user).to receive(:email).and_return("")
      expect(described_class.deletion_scheduled(user).to).to be_nil
    end
  end
end
