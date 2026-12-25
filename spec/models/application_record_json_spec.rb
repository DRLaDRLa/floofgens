# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationRecord do
  it "refuses to serialize a model without a blueprint" do
    expect { UserSession.new.as_json }.to raise_error(NotImplementedError, /UserSession has no blueprint/)
    expect { [UserSession.new].to_json }.to raise_error(NotImplementedError)
  end
end
