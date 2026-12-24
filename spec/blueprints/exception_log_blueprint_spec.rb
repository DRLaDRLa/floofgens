# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExceptionLogBlueprint do
  let(:message) { "Error from 1.2.3.4 and admin@example.com" }
  let(:extra_params) { { "nested" => { "inner" => "admin@example.com 4.3.2.1" } } }
  let(:exception_log) { create(:exception_log, message: message, extra_params: extra_params) }

  # Goes through the model, since that is how the controller serializes it
  def json_for(viewer)
    CurrentUser.scoped(viewer) { exception_log.as_json }
  end

  it "never includes the IP address" do
    %i[staff_user janitor_user moderator_user admin_user].each do |factory|
      expect(json_for(create(factory)).keys).to match_array(
        %w[id created_at updated_at class_name version extra_params message trace code user_id],
      )
    end
  end

  it "scrubs the message and extra params for non-admins" do
    %i[staff_user janitor_user moderator_user].each do |factory|
      expect(json_for(create(factory))).to include(
        "message"      => "Error from [IP PROTECTED] and [EMAIL PROTECTED]",
        "extra_params" => { "nested" => { "inner" => "[EMAIL PROTECTED] [IP PROTECTED]" } },
      )
    end
  end

  it "keeps the message and extra params intact for admins" do
    expect(json_for(create(:admin_user))).to include("message" => message, "extra_params" => extra_params)
  end
end
