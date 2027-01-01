# frozen_string_literal: true

module Maintenance
  module User
    class DeletionsController < ApplicationController
      before_action :logged_in_only
      before_action -> { check_lockdown(:accounts, staff_exempt: false) }, except: %i[cancel]

      def show
      end

      def destroy
        UserDeletion.new(CurrentUser.user, params[:password]).request!
        redirect_to(maintenance_user_deletion_path, notice: "Your account will be deactivated in 24 hours")
      rescue UserDeletion::ValidationError => e
        render_expected_error(400, e)
      end

      def cancel
        cancelled = UserDeletion.new(CurrentUser.user).cancel!
        redirect_to(home_users_path, notice: cancelled ? "Account deactivation cancelled" : "Your account is not scheduled for deactivation")
      end
    end
  end
end
