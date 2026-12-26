# frozen_string_literal: true

module Staff
  module Post
    class PostsController < ApplicationController
      before_action :approver_only, except: %i[regenerate_thumbnails regenerate_videos]
      before_action :janitor_only, only: %i[regenerate_thumbnails regenerate_videos ai_check reowner]
      before_action :admin_only, only: [:expunge]
      skip_before_action :api_check

      respond_to :html, :json

      def confirm_delete
        @post = ::Post.find(params[:id])
        @reason = @post.pending_flag&.reason || ""
        @reason = "" if @post.pending_flag&.needs_staff_reason?

        @dnp = @post.avoid_posting_tags
      end

      # Deletes the given post
      # ### Parameters
      # * `dmail` [`String | nil`]: optional DMail body/template. If present, a DMail notifying the
      # uploader of the post's deletion will be sent. Does replace supported variables.
      def delete
        @post = ::Post.find(params[:id])

        if params[:commit] == "Delete"
          # Needs to be in here to prevent `Cancel` from getting rejected w/ empty reason.
          # NOTE: Kinda redundant, as it's checked in `Post.delete!`, but wouldn't surface the error to the user otherwise.
          if params[:reason].blank?
            if @post.pending_flag.nil? || params[:from_flag].blank?
              message = "You must provide a reason for the deletion"
              return render_expected_error(422, message) if request.format.json?
              flash[:notice] = message
              return redirect_to(confirm_delete_staff_post_post_path(@post, q: params[:q].presence))
            elsif @post.pending_flag.needs_staff_reason?
              message = "You must explicitly provide a deletion reason for this flag"
              return render_expected_error(422, message) if request.format.json?
              flash[:notice] = message
              return redirect_to(confirm_delete_staff_post_post_path(@post, q: params[:q].presence))
            end
            # Pre-replace the reason so it's not found later
            params[:dmail] = params[:dmail].presence&.gsub("%REASON%", @post.pending_flag.reason)
          end

          if @post.is_deleted?
            message = "Post ##{@post.id} is already deleted"
            respond_to do |format|
              format.html do
                flash[:notice] = message
                redirect_to(post_path(@post, q: params[:q].presence))
              end
              format.json { render_json_error(409, message, reason: message) }
            end
            return
          end
          unless @post.delete!(params[:reason])
            message = @post.errors.full_messages.join("; ")
            respond_to do |format|
              format.html do
                flash[:notice] = message
                redirect_to(post_path(@post, q: params[:q].presence))
              end
              format.json { render_validation_error(@post, reason: message) }
            end
            return
          end

          # Transfer data to parent
          if @post.parent_id.present?
            @post.copy_sources_to_parent if params[:copy_sources].present?
            @post.copy_tags_to_parent if params[:copy_tags].present?

            if params[:move_favorites].present?
              @post.give_favorites_to_parent
              @post.give_post_sets_to_parent
            end

            @post.parent.save if params[:copy_tags].present? || params[:copy_sources].present? || params[:move_favorites].present?
          end

          if params[:dmail].present?
            reason = params[:reason].to_s
            Dmail.create_automated({
              to_id: @post.uploader_id,
              title: @post.substitute_deletion_dmail_template(params[:dmail_title], reason) || "Post ##{params[:id]} has been deleted",
              body: @post.substitute_deletion_dmail_template(params[:dmail], reason),
            })
          end
        end

        respond_with(@post) do |format|
          format.html { redirect_to(post_path(@post, q: params[:q].presence)) }
        end
      end

      def undelete
        @post = ::Post.find(params[:id])
        @post.undelete!
        respond_with(@post)
      end

      def confirm_move_favorites
        @post = ::Post.find(params[:id])
      end

      def move_favorites
        @post = ::Post.find(params[:id])
        if params[:commit] == "Submit"
          @post.give_favorites_to_parent
          @post.give_post_sets_to_parent
        end
        redirect_to(post_path(@post))
      end

      def expunge
        @post = ::Post.find(params[:id])
        @post.expunge!(reason: params[:reason])
        respond_with(@post)
      end

      def regenerate_thumbnails
        @post = ::Post.find(params[:id])

        options = {}
        if (value = parse_ffmpeg_style_timestamp(params[:still_timestamp]))
          options[:still_timestamp] = value
        end

        # TODO: post event when still_timestamp

        @post.regenerate_image_samples!(options)
        respond_with(@post)
      end

      def regenerate_videos
        @post = ::Post.find(params[:id])
        raise ::User::PrivilegeError, "Cannot regenerate thumbnails on deleted images" if @post.is_deleted?
        @post.regenerate_video_samples!
        respond_with(@post)
      end

      def ai_check
        @post = ::Post.find(params[:id])
        @ai_result = @post.check_for_ai_content
        redirect_back fallback_location: post_path(@post)
      end

      def previous_owners
        @post = ::Post.find(params[:id])
        @previous_owners = @post.previous_version_uploaders
        respond_with(@previous_owners) do |format|
          format.json { render json: @previous_owners.map { |owner| owner.slice(:id, :name) }.to_json }
        end
      end

      def reowner
        @post = ::Post.find(params[:id])

        reowner_params = new_reowner_params
        @new_owner = User.find_by_name_or_id(reowner_params[:new_owner]) # rubocop:disable Rails/DynamicFindBy
        if @new_owner.blank?
          message = "New owner could not be found. Try using !<userId> instead of a name."
          return render_expected_error(422, message) if request.format.json?
          flash[:alert] = message
          return
        end
        reowner_versions = ActiveModel::Type::Boolean.new.cast(reowner_params[:reowner_versions])
        post_events = ActiveModel::Type::Boolean.new.cast(reowner_params[:post_events])
        karma = ActiveModel::Type::Boolean.new.cast(reowner_params[:karma])

        old_owner_id = @post.reowner!(@new_owner, reowner_versions: reowner_versions, post_events: post_events, karma: karma)

        if old_owner_id.present? && !post_events
          # Always log the change somewhere
          StaffAuditLog.log(:post_owner_reassign, CurrentUser.user, { old_user_id: old_owner_id, new_user_id: @new_owner.id, query: "", post_ids: [@post.id] })
        end

        respond_with(@post)
      end

      private

      def new_reowner_params
        params.require(:reowner)
              .permit(%i[new_owner reowner_versions post_events karma])
              .with_defaults(reowner_versions: false, post_events: true, karma: true)
      end

      # Returns nil if the format doesn't match.
      def parse_ffmpeg_style_timestamp(str)
        str = str.to_s.strip
        return nil if str.blank?

        if (match = str.match(/\A(?:(\d+):)?(\d{1,2}):(\d{1,2}(?:\.\d+)?)\z/))
          # [H:]M:S[.m]
          hours = match[1] ? Integer(match[1]) : 0
          mins = Integer(match[2])
          secs = Float(match[3])
          (hours * 3600) + (mins * 60) + secs
        elsif (match = str.match(/\A(\d+(?:\.\d*)?|(?:\d*\.\d+))(ms|us|s)?\z/))
          # (S[.m]|[S].m)['s'|'ms'|'us']
          count = Float(match[1])
          scale = case match[2]
                  when "ms" then 0.001
                  when "us" then 0.000001
                  else 1
                  end
          count * scale
        end
      rescue ArgumentError
        nil
      end
    end
  end
end
