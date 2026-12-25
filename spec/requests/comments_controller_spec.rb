# frozen_string_literal: true

require "rails_helper"

# hide_comment    POST   /comments/:id/hide(.:format)     comments#hide
# unhide_comment  POST   /comments/:id/unhide(.:format)   comments#unhide
# warning_comment POST   /comments/:id/warning(.:format)  comments#warning
# search_comments GET    /comments/search(.:format)       comments#search
# comments        GET    /comments(.:format)              comments#index
#                 POST   /comments(.:format)              comments#create
# new_comment     GET    /comments/new(.:format)          comments#new
# edit_comment    GET    /comments/:id/edit(.:format)     comments#edit
# comment         GET    /comments/:id(.:format)          comments#show
#                 PATCH  /comments/:id(.:format)          comments#update
#                 PUT    /comments/:id(.:format)          comments#update
#                 DELETE /comments/:id(.:format)          comments#destroy
# comments_post   GET    /posts/:id/comments(.:format)    comments#for_post

RSpec.describe CommentsController do
  let(:member)       { RSpec::Mocks.with_temporary_scope { create(:user) } }
  let(:other_member) { create(:user) }
  let(:janitor)      { create(:janitor_user) }
  let(:moderator)    { create(:moderator_user) }
  let(:admin)        { create(:admin_user) }

  let(:comment)        { CurrentUser.scoped(member) { create(:comment) } }
  let(:hidden_comment) { CurrentUser.scoped(member) { create(:hidden_comment) } }

  around { |example| CurrentUser.scoped(member) { example.run } }

  # ---------------------------------------------------------------------------
  # GET /comments — index by comment (default)
  # ---------------------------------------------------------------------------

  describe "GET /comments" do
    it "returns 200 for anonymous" do
      comment
      get comments_path
      expect(response).to have_http_status(:ok)
    end

    it "returns comment records as JSON" do
      comment
      get comments_path(format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.pluck("id")).to include(comment.id)
    end

    it "filters by body_matches" do
      comment
      other = CurrentUser.scoped(member) { create(:comment, body: "uniqueterm") }
      get comments_path(format: :json, search: { body_matches: "uniqueterm" })
      expect(response.parsed_body.pluck("id")).to include(other.id)
      expect(response.parsed_body.pluck("id")).not_to include(comment.id)
    end

    describe "revealing filtered comments" do
      let(:member) { RSpec::Mocks.with_temporary_scope { create(:user, comment_threshold: 0, show_hidden_comments: false) } }

      def comment_ids
        response.parsed_body.css("article.comment").map { |node| node["data-comment-id"].to_i }
      end

      def toggle_link(label)
        response.parsed_body.css("a").find { |link| link.text == label }["href"]
      end

      def toggle
        response.parsed_body.css("div.filtered-comments-toggle")
      end

      def post_comments_html(post)
        get comments_post_path(post, format: :json)
        response.parsed_body.fetch("html")
      end

      describe "on a search that only matches filtered comments" do
        let(:search) { { body_matches: "needle", order: "score" } }
        let!(:low) { create(:comment, body: "needle", score: -2) }

        before do
          create(:comment, body: "unrelated")
          sign_in_as member
          get comments_path(search: search, limit: 10, page: 1)
        end

        it "hides the low-scoring match by default" do
          expect(comment_ids).to be_empty
        end

        it "links Show Filtered Comments to the same query, order and limit without the page" do
          reveal = toggle_link("Show Filtered Comments")
          expect(Rack::Utils.parse_nested_query(URI.parse(reveal).query)).to eq(
            "search" => search.stringify_keys, "limit" => "10", "show_filtered" => "1",
          )
        end

        it "shows the low-scoring match after Show Filtered Comments" do
          get toggle_link("Show Filtered Comments")
          expect(comment_ids).to eq([low.id])
        end

        it "hides the match again after Hide Filtered Comments" do
          get toggle_link("Show Filtered Comments")
          get toggle_link("Hide Filtered Comments")
          expect(response).to have_http_status(:ok)
          expect(comment_ids).to be_empty
        end

        it "does not change the viewer's comment threshold" do
          get toggle_link("Show Filtered Comments")
          get toggle_link("Hide Filtered Comments")
          expect(member.reload.comment_threshold).to eq(0)
        end
      end

      describe "the viewer's own hidden comment" do
        let!(:hidden) { hidden_comment }

        before do
          create(:comment, score: -2)
          sign_in_as member
        end

        it "is filtered from the HTML index by default" do
          get comments_path
          expect(comment_ids).to be_empty
        end

        it "is shown after Show Filtered Comments" do
          get comments_path
          get toggle_link("Show Filtered Comments")
          expect(comment_ids).to include(hidden.id)
        end

        it "does not change the viewer's show_hidden_comments setting when revealed" do
          get comments_path
          get toggle_link("Show Filtered Comments")
          expect(member.reload.show_hidden_comments?).to be(false)
        end

        it "stays out of the JSON index" do
          get comments_path(format: :json)
          expect(response.parsed_body).to be_empty
        end

        it "stays out of the JSON index when show_filtered is passed" do
          get comments_path(format: :json, show_filtered: 1)
          expect(response.parsed_body).to be_empty
        end

        it "is returned by a JSON ID search" do
          get comments_path(format: :json, search: { id: hidden.id })
          expect(response.parsed_body.pluck("id")).to eq([hidden.id])
        end
      end

      describe "ID searches" do
        let!(:visible) { create(:comment, score: 5) }
        let!(:low) { create(:comment, score: -2) }

        before { sign_in_as member }

        it "return a filtered comment" do
          get comments_path(search: { id: low.id })
          expect(comment_ids).to eq([low.id])
        end

        it "omit the toggle" do
          get comments_path(search: { id: low.id })
          expect(toggle).to be_empty
        end

        it "omit the toggle when show_filtered is passed" do
          get comments_path(search: { id: visible.id }, show_filtered: 1)
          expect(toggle).to be_empty
        end
      end

      describe "when nothing is filtered" do
        let!(:visible) { create(:comment, score: 5) }
        let!(:neutral) { create(:comment, score: 0) }

        before { sign_in_as member }

        it "lists every comment" do
          get comments_path
          expect(comment_ids).to contain_exactly(visible.id, neutral.id)
        end

        it "omits the toggle" do
          get comments_path
          expect(toggle).to be_empty
        end

        it "omits the toggle when show_filtered is passed" do
          get comments_path(show_filtered: 1)
          expect(toggle).to be_empty
        end
      end

      describe "another user's hidden comment" do
        let!(:hidden) { hidden_comment }

        context "for an anonymous viewer" do
          it "stays out of the index when show_filtered is passed" do
            get comments_path(show_filtered: 1)
            expect(response).to have_http_status(:ok)
            expect(comment_ids).not_to include(hidden.id)
          end

          it "stays out of the post's comment list" do
            expect(post_comments_html(hidden.post)).to be_blank
          end
        end

        context "for another member" do
          before { sign_in_as other_member }

          it "stays out of the index when show_filtered is passed" do
            get comments_path(show_filtered: 1)
            expect(response).to have_http_status(:ok)
            expect(comment_ids).not_to include(hidden.id)
          end

          it "stays out of the post's comment list" do
            expect(post_comments_html(hidden.post)).to be_blank
          end
        end
      end

      describe "for staff with show_hidden_comments off" do
        let!(:hidden) { hidden_comment }

        before do
          create(:sticky_comment, is_hidden: true)
          create(:comment)
          moderator.update!(show_hidden_comments: false)
          sign_in_as moderator
        end

        it "applies explicit is_hidden and is_sticky filters" do
          get comments_path(show_filtered: 1, search: { is_hidden: "true", is_sticky: "false" })
          expect(comment_ids).to eq([hidden.id])
        end

        it "shows the hidden comment in the post's comment list" do
          expect(post_comments_html(hidden.post)).to include(%(id="comment-#{hidden.id}"))
        end
      end

      describe "a low-scoring sticky comment in a comment-disabled section" do
        let!(:regular) { create(:comment) }
        let!(:sticky) { create(:sticky_comment, post: regular.post, score: -2) }

        before do
          regular.post.update_columns(is_comment_disabled: true)
          Comment::SearchMethods.clear_comment_disabled_cache
          sign_in_as member
        end

        after { Comment::SearchMethods.clear_comment_disabled_cache }

        it "is the only comment in the index" do
          get comments_path
          expect(comment_ids).to eq([sticky.id])
        end

        it "is the only comment in the index when show_filtered is passed" do
          get comments_path(show_filtered: 1)
          expect(comment_ids).to eq([sticky.id])
        end

        it "is shown in the post's comment list" do
          expect(post_comments_html(regular.post)).to include(%(id="comment-#{sticky.id}"))
        end

        it "is the only comment shown in the post's comment list" do
          expect(post_comments_html(regular.post)).not_to include(%(id="comment-#{regular.id}"))
        end
      end
    end

    describe "body_matches page cap" do
      before { stub_const("Comment::BODY_SEARCH_WINDOW", 4) }

      it "allows pages within the search window" do
        get comments_path(format: :json, limit: 2, page: 2, search: { body_matches: "uniqueterm" })
        expect(response).to have_http_status(:ok)
      end

      it "returns 410 for pages beyond the search window without running the search" do
        allow(Comment).to receive(:search_unrestricted).and_call_original
        get comments_path(format: :json, limit: 2, page: 3, search: { body_matches: "uniqueterm" })
        expect(response).to have_http_status(:gone)
        expect(Comment).not_to have_received(:search_unrestricted)
      end

      it "does not cap pages for wildcard body searches" do
        get comments_path(format: :json, limit: 2, page: 3, search: { body_matches: "unique*" })
        expect(response).to have_http_status(:ok)
      end
    end

    describe "body_matches timeout" do
      it "returns 422 without logging an exception" do
        allow(Comment).to receive(:search_unrestricted).and_raise(ActiveRecord::QueryCanceled)
        expect do
          get comments_path(format: :json, search: { body_matches: "her" })
        end.not_to change(ExceptionLog, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "still logs timeouts for other searches" do
        allow(Comment).to receive(:search_unrestricted).and_raise(ActiveRecord::QueryCanceled)
        expect do
          get comments_path(format: :json, search: { post_id: "1" })
        end.to change(ExceptionLog, :count).by(1)
        expect(response).to have_http_status(:internal_server_error)
      end
    end

    describe "is_hidden search param" do
      it "returns 403 for anonymous — param is not permitted" do
        get comments_path(format: :json, search: { is_hidden: "true" })
        expect(response).to have_http_status(:forbidden)
      end

      it "is accepted for moderators without raising an error" do
        sign_in_as moderator
        get comments_path(format: :json, search: { is_hidden: "true" })
        expect(response).to have_http_status(:ok)
      end
    end

    describe "created_at search param" do
      it "returns 422 for invalid created_at value in HTML format" do
        get comments_path(search: { created_at: "999999999999999999999" })
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns 422 for invalid created_at value in JSON format" do
        get comments_path(format: :json, search: { created_at: "999999999999999999999" })
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    describe "post_tags_match search param" do
      it "returns 403 for anonymous — param is not permitted" do
        get comments_path(format: :json, search: { post_tags_match: "tag1 tag2" })
        expect(response).to have_http_status(:forbidden)
      end

      it "is accepted for members without raising an error" do
        sign_in_as member
        get comments_path(format: :json, search: { post_tags_match: "tag1 tag2" })
        expect(response).to have_http_status(:ok)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # GET /comments?group_by=post — index by post
  # ---------------------------------------------------------------------------

  describe "GET /comments?group_by=post" do
    it "returns 200" do
      comment
      get comments_path(group_by: "post")
      expect(response).to have_http_status(:ok)
    end

    it "renders posts in the posts API format, without counting hidden comments" do
      comment.post.update_columns(comment_count: 5, public_comment_count: 3)
      get comments_path(group_by: "post", format: :json)

      rendered = response.parsed_body.sole
      expect(rendered["stats"]["comment_count"]).to eq(3)
      get post_path(comment.post, format: :json)
      expect(rendered).to eq(response.parsed_body)
    end
  end

  # ---------------------------------------------------------------------------
  # GET /comments/search
  # ---------------------------------------------------------------------------

  describe "GET /comments/search" do
    it "returns 200" do
      get search_comments_path
      expect(response).to have_http_status(:ok)
    end
  end

  # ---------------------------------------------------------------------------
  # GET /comments/:id — show
  # ---------------------------------------------------------------------------

  describe "GET /comments/:id" do
    it "returns 200 for a visible comment" do
      get comment_path(comment)
      expect(response).to have_http_status(:ok)
    end

    it "redirects anonymous to login for a hidden comment" do
      get comment_path(hidden_comment)
      expect(response).to have_http_status(:redirect)
    end

    it "returns 403 for a hidden comment when viewed by another member" do
      sign_in_as other_member
      get comment_path(hidden_comment)
      expect(response).to have_http_status(:forbidden)
    end

    it "returns 200 for a hidden comment when the viewer is a moderator" do
      sign_in_as moderator
      get comment_path(hidden_comment)
      expect(response).to have_http_status(:ok)
    end

    it "returns 404 for a non-existent comment" do
      get comment_path(-1)
      expect(response).to have_http_status(:not_found)
    end

    it "includes the current user's vote in the JSON payload" do
      voter = create(:user)
      CurrentUser.scoped(voter) { create(:comment_vote, comment: comment, user: voter, score: 1) }
      sign_in_as voter
      get comment_path(comment, format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["vote"]).to eq(1)
    end

    it "returns 0 for the vote field when the current user has not voted" do
      sign_in_as other_member
      get comment_path(comment, format: :json)
      expect(response.parsed_body["vote"]).to eq(0)
    end
  end

  # ---------------------------------------------------------------------------
  # GET /posts/:id/comments — for_post
  # ---------------------------------------------------------------------------

  describe "GET /posts/:id/comments" do
    it "expands only the requested post with sticky comments first" do
      regular = create(:comment, score: -100)
      sticky = create(:sticky_comment, post: regular.post)
      create(:comment)
      get comments_post_path(regular.post, format: :json)
      articles = Nokogiri::HTML.fragment(response.parsed_body.fetch("html")).css("article.comment")
      expect(articles.map { |node| node["data-comment-id"].to_i }).to eq([sticky.id, regular.id])
      expect(articles.last["class"]).to include("below-threshold")
    end

    it "returns JSON with an html key" do
      get comments_post_path(comment.post, format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("html")
    end
  end

  # ---------------------------------------------------------------------------
  # GET /comments/new
  # ---------------------------------------------------------------------------

  describe "GET /comments/new" do
    it "redirects anonymous to login (member_only)" do
      get new_comment_path
      expect(response).to have_http_status(:redirect)
    end

    it "returns 200 for a member" do
      sign_in_as member
      get new_comment_path
      expect(response).to have_http_status(:ok)
    end
  end

  # ---------------------------------------------------------------------------
  # GET /comments/:id/edit
  # ---------------------------------------------------------------------------

  describe "GET /comments/:id/edit" do
    it "returns 200 for the creator" do
      sign_in_as member
      get edit_comment_path(comment)
      expect(response).to have_http_status(:ok)
    end

    it "returns 200 for an admin" do
      sign_in_as admin
      get edit_comment_path(comment)
      expect(response).to have_http_status(:ok)
    end

    it "returns 403 for a non-creator member" do
      sign_in_as other_member
      get edit_comment_path(comment)
      expect(response).to have_http_status(:forbidden)
    end

    it "redirects anonymous to login (member_only)" do
      get edit_comment_path(comment)
      expect(response).to have_http_status(:redirect)
    end
  end

  # ---------------------------------------------------------------------------
  # POST /comments — create
  # ---------------------------------------------------------------------------

  describe "POST /comments" do
    let(:post_record) { create(:post) }

    it "redirects anonymous to login (member_only)" do
      post comments_path, params: { comment: { body: "test", post_id: post_record.id } }
      expect(response).to have_http_status(:redirect)
    end

    it "creates a comment and sets flash notice for valid params" do
      expect do
        sign_in_as member
        post comments_path, params: { comment: { body: "new comment", post_id: post_record.id } }
      end.to change(Comment, :count).by(1)
      expect(flash[:notice]).to eq("Comment posted")
    end

    it "does not create a comment and sets flash with error for empty body" do
      expect do
        sign_in_as member
        post comments_path, params: { comment: { body: "", post_id: post_record.id } }
      end.not_to change(Comment, :count)
      expect(flash[:notice]).to be_present
    end

    it "returns 201 with the comment as JSON" do
      sign_in_as member
      post comments_path(format: :json), params: { comment: { body: "new comment", post_id: post_record.id } }
      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("id" => Comment.maximum(:id), "body" => "new comment")
    end

    it "returns 422 with errors as JSON for an empty body" do
      sign_in_as member
      post comments_path(format: :json), params: { comment: { body: "", post_id: post_record.id } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to include("success" => false, "message" => /Body/, "errors" => include("body"))
    end
  end

  # ---------------------------------------------------------------------------
  # PATCH /comments/:id — update
  # ---------------------------------------------------------------------------

  describe "PATCH /comments/:id" do
    it "redirects anonymous to login (member_only)" do
      patch comment_path(comment), params: { comment: { body: "updated" } }
      expect(response).to have_http_status(:redirect)
    end

    it "updates the body for the creator and redirects to the post" do
      sign_in_as member
      patch comment_path(comment), params: { comment: { body: "updated body" } }
      expect(comment.reload.body).to eq("updated body")
      expect(response).to redirect_to(post_path(comment.post_id))
    end

    it "returns 403 for a non-creator member" do
      sign_in_as other_member
      patch comment_path(comment), params: { comment: { body: "hacked" } }
      expect(response).to have_http_status(:forbidden)
    end

    it "returns 200 with the updated comment as JSON" do
      sign_in_as member
      patch comment_path(comment, format: :json), params: { comment: { body: "updated body" } }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["body"]).to eq("updated body")
    end

    it "returns 422 with errors as JSON for an empty body" do
      sign_in_as member
      patch comment_path(comment, format: :json), params: { comment: { body: "" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to include("body")
    end
  end

  # ---------------------------------------------------------------------------
  # DELETE /comments/:id — destroy (admin_only)
  # ---------------------------------------------------------------------------

  describe "DELETE /comments/:id" do
    it "destroys the comment for an admin" do
      comment
      sign_in_as admin
      expect { delete comment_path(comment) }.to change(Comment, :count).by(-1)
    end

    it "returns 403 for a moderator (admin_only)" do
      sign_in_as moderator
      delete comment_path(comment)
      expect(response).to have_http_status(:forbidden)
    end

    it "returns 403 for a member (admin_only)" do
      sign_in_as member
      delete comment_path(comment)
      expect(response).to have_http_status(:forbidden)
    end
  end

  # ---------------------------------------------------------------------------
  # POST /comments/:id/hide
  # ---------------------------------------------------------------------------

  describe "POST /comments/:id/hide" do
    it "hides the comment for a moderator" do
      sign_in_as moderator
      post hide_comment_path(comment)
      expect(comment.reload.is_hidden).to be(true)
    end

    it "hides the comment for the creator" do
      sign_in_as member
      post hide_comment_path(comment)
      expect(comment.reload.is_hidden).to be(true)
    end

    it "returns 403 for an unrelated member" do
      sign_in_as other_member
      post hide_comment_path(comment)
      expect(response).to have_http_status(:forbidden)
    end

    it "redirects anonymous to login (member_only)" do
      post hide_comment_path(comment)
      expect(response).to have_http_status(:redirect)
    end

    it "returns 200 as JSON" do
      sign_in_as moderator
      post hide_comment_path(comment, format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["is_hidden"]).to be(true)
    end

    it "returns 422 as JSON when the comment cannot be saved" do
      comment.update_columns(body: "")
      sign_in_as moderator
      post hide_comment_path(comment, format: :json)
      expect(response).to have_http_status(:unprocessable_content)
      expect(comment.reload.is_hidden).to be(false)
    end
  end

  # ---------------------------------------------------------------------------
  # POST /comments/:id/unhide (moderator_only)
  # ---------------------------------------------------------------------------

  describe "POST /comments/:id/unhide" do
    it "unhides the comment for a moderator" do
      sign_in_as moderator
      post unhide_comment_path(hidden_comment)
      expect(hidden_comment.reload.is_hidden).to be(false)
    end

    it "returns 403 for a member (moderator_only)" do
      sign_in_as member
      post unhide_comment_path(hidden_comment)
      expect(response).to have_http_status(:forbidden)
    end
  end

  # ---------------------------------------------------------------------------
  # POST /comments/:id/warning (moderator_only)
  # ---------------------------------------------------------------------------

  describe "POST /comments/:id/warning" do
    it "applies a warning and returns JSON with an html key" do
      sign_in_as moderator
      post warning_comment_path(comment), params: { record_type: "warning" }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("html")
      expect(comment.reload.warning_type).to eq("warning")
    end

    it "removes a warning when record_type is unmark" do
      CurrentUser.scoped(moderator) { comment.user_warned!("warning", moderator) }
      sign_in_as moderator
      post warning_comment_path(comment), params: { record_type: "unmark" }
      expect(comment.reload.warning_type).to be_nil
    end

    it "returns 403 for a member (moderator_only)" do
      sign_in_as member
      post warning_comment_path(comment), params: { record_type: "warning" }
      expect(response).to have_http_status(:forbidden)
    end
  end

  # ---------------------------------------------------------------------------
  # ensure_lockdown_disabled — cross-cutting behaviour
  # ---------------------------------------------------------------------------

  describe "lockdown behaviour" do
    before do
      allow(Security::Lockdown).to receive(:comments_disabled?).and_return(true)
    end

    it "denies a non-staff member when comments are locked down" do
      sign_in_as member
      post comments_path, params: { comment: { body: "test", post_id: create(:post).id } }
      expect(response).to have_http_status(:forbidden)
    end

    it "allows staff (moderator) through when comments are locked down" do
      post_record = create(:post)
      sign_in_as moderator
      post comments_path, params: { comment: { body: "test", post_id: post_record.id } }
      expect(response).not_to have_http_status(:forbidden)
    end
  end

  # ---------------------------------------------------------------------------
  # comment_params filtering
  # ---------------------------------------------------------------------------

  describe "comment_params filtering" do
    let(:post_record) { create(:post) }

    describe "is_sticky" do
      it "raises 403 for a regular member (unpermitted parameter)" do
        sign_in_as member
        post comments_path, params: { comment: { body: "test", post_id: post_record.id, is_sticky: true } }
        expect(response).to have_http_status(:forbidden)
      end

      it "is accepted for a janitor" do
        sign_in_as janitor
        post comments_path, params: { comment: { body: "test", post_id: post_record.id, is_sticky: true } }
        expect(Comment.last.is_sticky).to be(true)
      end
    end

    describe "is_hidden" do
      it "raises 403 for a regular member (unpermitted parameter)" do
        sign_in_as member
        post comments_path, params: { comment: { body: "test", post_id: post_record.id, is_hidden: true } }
        expect(response).to have_http_status(:forbidden)
      end

      it "is accepted for a moderator" do
        sign_in_as moderator
        post comments_path, params: { comment: { body: "test", post_id: post_record.id, is_hidden: true } }
        expect(Comment.last.is_hidden).to be(true)
      end
    end
  end
end
