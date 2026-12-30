# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserDeletionSweepJob do
  let(:user) { create(:user, deletion_requested_at: 25.hours.ago) }

  before { user }

  def perform
    described_class.new.perform
  end

  it "deletes an account past the grace period, credited to its owner" do
    perform
    expect(user.reload).to have_attributes(name: "user_#{user.id}", deletion_requested_at: nil)
    expect(ModAction.last).to have_attributes(action: "user_delete", creator_id: user.id)
  end

  it "leaves accounts alone that are not due or not scheduled" do
    pending_user = create(:user, deletion_requested_at: 23.hours.ago)
    other = create(:user)
    expect { perform }.not_to(change { [pending_user.reload.attributes, other.reload.attributes] })
  end

  it "waits while account changes are locked down" do
    allow(Security::Lockdown).to receive(:accounts_disabled?).and_return(true)
    expect { perform }.not_to(change { user.reload.attributes })
  end

  it "cancels instead of deleting when staff invalidated the password" do
    user.update_columns(password_hash: "", bcrypt_password_hash: "*AC*")
    expect { perform }.not_to(change { user.reload.name })
    expect(user.deletion_requested_at).to be_nil
    expect(ModAction.last).to have_attributes(action: "user_delete_cancel", creator_id: User.system.id)
  end

  it "cancels instead of deleting when a ban prevents login" do
    CurrentUser.as_system { create(:hard_ban, user: user) }
    expect { perform }.not_to(change { user.reload.name })
    expect(user.deletion_requested_at).to be_nil
  end

  it "carries on after an unexpected failure, keeping the request for the next run" do
    second = create(:user, deletion_requested_at: 25.hours.ago)
    allow(UserDeletion).to receive(:new).and_call_original
    allow(UserDeletion).to receive(:new).with(user).and_return(instance_double(UserDeletion).tap { |d| allow(d).to receive(:delete!).and_raise(ActiveRecord::StatementInvalid) })
    perform
    expect(user.reload.deletion_requested_at).to be_present
    expect(second.reload.name).to eq("user_#{second.id}")
  end
end
