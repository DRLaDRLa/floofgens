# frozen_string_literal: true

module Maintenance
  module User
    class DeletionMailer < ApplicationMailer
      def deletion_scheduled(user)
        return unless deliverable_email?(user)

        @user = user
        mail(
          to: user_email(@user),
          subject: "#{Danbooru.config.app_name} Account Deletion Scheduled",
        )
      end
    end
  end
end
