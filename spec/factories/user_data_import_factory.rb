# frozen_string_literal: true

FactoryBot.define do
  factory :user_data_import do
    user_id { create(:user).id }
    status { "pending" }
    file_name { "export.json" }
    file_size { 1_024 }
    creator_ip_addr { "127.0.0.1" }
    document { {} }
    # Skip model validations (e.g. an attached upload or a parsed document) so
    # specs that only need a row to exist don't depend on them. Specs that test
    # validations should use `build` rather than `create`.
    to_create { |import| import.save!(validate: false) }
  end
end
