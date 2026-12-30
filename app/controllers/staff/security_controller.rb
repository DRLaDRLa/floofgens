# frozen_string_literal: true

module Staff
  class SecurityController < ApplicationController
    respond_to :html
    before_action :admin_only

    def index
    end

    def panic
      Security::Lockdown::FEATURE_NAMES.each_key do |feature|
        Security::Lockdown.public_send(:"#{feature}_disabled=", "1")
      end

      StaffAuditLog.log(:lockdown_panic, CurrentUser.user)
      redirect_to staff_security_index_path
    end

    def enact
      params = lockdown_params

      params.each do |feature, state|
        Security::Lockdown.public_send(:"#{feature}_disabled=", state) if state.present?
      end

      StaffAuditLog.log(:lockdown_uploads, CurrentUser.user, { params: params })
      redirect_to staff_security_index_path
    end

    def uploads_min_level
      new_level = params[:uploads_min_level][:min_level].to_i
      raise ArgumentError, "#{new_level} is not valid" unless User.level_hash.values.include? new_level
      if new_level != Security::Lockdown.uploads_min_level
        Security::Lockdown.uploads_min_level = new_level
        StaffAuditLog.log(:min_upload_level, CurrentUser.user, { level: new_level })
      end
      redirect_to staff_security_index_path
    end

    def uploads_hide_pending
      duration = params[:uploads_hide_pending][:duration].to_f
      if duration >= 0 && duration != Security::Lockdown.hide_pending_posts_for
        Security::Lockdown.hide_pending_posts_for = duration
        StaffAuditLog.log(:hide_pending_posts_for, CurrentUser.user, { duration: duration })
      end
      redirect_to staff_security_index_path
    end

    def maintenance
      params = maintenance_params

      if params[:async_upload_processing].present?
        Setting.async_upload_processing = params[:async_upload_processing] == "1"
      end

      redirect_to staff_security_index_path
    end

    def lockdown_params
      params.fetch(:lockdown, {}).permit(Security::Lockdown::FEATURE_NAMES.keys)
    end

    def maintenance_params
      permitted_params = %i[async_upload_processing]
      params.fetch(:maintenance, {}).permit(permitted_params)
    end
  end
end
