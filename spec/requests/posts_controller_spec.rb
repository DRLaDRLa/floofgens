# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostsController do
  include_context "as admin"

  # ---------------------------------------------------------------------------
  # GET /posts — index
  # ---------------------------------------------------------------------------

  describe "GET /posts" do
    # Stub tag_match to avoid stale ES index documents from rolled-back
    # transactions returning IDs that no longer exist in the DB.
    before { allow(Post).to receive(:tag_match).and_return(Post.all) }

    it "returns 200 for anonymous" do
      get posts_path
      expect(response).to have_http_status(:ok)
    end

    it "stars the subscribed tags among the related tags" do
      member = create(:user)
      create(:post, tag_string: "fox wolf")
      create(:tag_subscription, user: member, tag: Tag.find_by!(name: "wolf"))
      sign_in_as member
      get posts_path
      stars = Nokogiri::HTML(response.body).css("li.tag-list-item a.tag-list-wiki.subscribed")
      expect(stars.map { |a| a.ancestors("li").first["data-name"] }).to eq(["wolf"])
    end

    it "returns a posts collection in the legacy format when v1 is requested" do
      create(:post)

      get posts_path(format: :json), params: { v1: "true" }
      expect(response).to have_http_status(:ok)

      body = response.parsed_body
      expect(body.keys).to include("posts")
      expect(body["posts"].first).to include("id", "file", "score", "tags")
    end

    it "returns a post collection in the new format by default" do
      create(:post)

      get posts_path(format: :json)
      expect(response).to have_http_status(:ok)

      body = response.parsed_body
      expect(body).to be_an(Array)
      expect(body.first).to include("id", "files", "stats", "tags")
      expect(body.first["tags"]).to be_an(Array)
    end

    it "returns a post collection in the extended format when requested" do
      create(:post)

      get posts_path(format: :json), params: { mode: "extended" }
      expect(response).to have_http_status(:ok)

      body = response.parsed_body
      expect(body).to be_an(Array)
      expect(body.first).to include("id", "files", "stats", "tags")
      expect(body.first["tags"]).to be_an(Hash)
      expect(body.first["tags"]).to include("general")
      expect(body.first["tags"]["general"]).to be_an(Array)
    end

    it "returns a post collection in the thumbnail format when requested" do
      create(:post)

      get posts_path(format: :json), params: { mode: "thumbnail" }
      expect(response).to have_http_status(:ok)

      body = response.parsed_body
      expect(body).to be_an(Array)
      expect(body.first).to include("id", "tags", "rating", "file_ext", "uploader_id")
    end

    it "ignores the retired v2 param" do
      create(:post)

      get posts_path(format: :json), params: { v2: "true" }
      expect(response.parsed_body).to be_an(Array)
    end

    describe "atom feed" do
      it "titles entries with the humanized essential tags" do
        create(:post, tag_string: "fox")
        create(:artist_tag, name: "some_artist")
        create(:character_tag, name: "some_character_(species)")
        create(:copyright_tag, name: "some_copyright")
        create(:post, tag_string: "some_artist some_character_(species) some_copyright")

        get posts_path(format: :atom)
        expect(response).to have_http_status(:ok)
        titles = Nokogiri::XML(response.body).remove_namespaces!.xpath("//entry/title").map(&:text)
        expect(titles).to contain_exactly("some character (some copyright) created by some artist", "##{Post.minimum(:id)}")
      end

      it "loads tag categories and implications in one batch each instead of once per post" do
        create(:species_tag, name: "fox")
        create_list(:post, 3, tag_string: "fox wolf")
        queries = []
        callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].match?(/FROM "(tags|tag_implications)"/) }
        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get posts_path(format: :atom) }
        expect(queries.grep(/"tags"/).size).to be <= 1
        expect(queries.grep(/"tag_implications"/).size).to eq(1)
      end
    end

    describe "search trend recording" do
      before { allow(SearchTrendHourly).to receive(:record_query!) }

      it "records a first-page search" do
        get posts_path(format: :json), params: { tags: "fox" }
        expect(SearchTrendHourly).to have_received(:record_query!).with("fox", ip: anything)
      end

      it "records an explicit page 1" do
        get posts_path(format: :json), params: { tags: "fox", page: "1" }
        expect(SearchTrendHourly).to have_received(:record_query!)
      end

      it "does not record numbered pages past the first" do
        get posts_path(format: :json), params: { tags: "fox", page: "2" }
        expect(SearchTrendHourly).not_to have_received(:record_query!)
      end

      it "does not record sequential cursor pages" do
        get posts_path(format: :json), params: { tags: "fox", page: "b5" }
        expect(SearchTrendHourly).not_to have_received(:record_query!)
      end

      it "does not record clicks from the rising tags list" do
        get posts_path(format: :json), params: { tags: "fox", ref: "rising" }
        expect(SearchTrendHourly).not_to have_received(:record_query!)
      end
    end

    context "with a md5 param matching a post" do
      let(:post) { create(:post) }

      it "redirects to the post page for HTML" do
        get posts_path(md5: post.md5)
        expect(response).to redirect_to(post_path(post))
      end

      it "returns the post as JSON" do
        get posts_path(md5: post.md5, format: :json)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("id" => post.id, "files" => be_a(Hash))
      end

      it "returns the wrapped post as JSON when v1 is requested" do
        get posts_path(md5: post.md5, format: :json), params: { v1: "true" }
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("post" => hash_including("id" => post.id))
      end
    end

    context "with an md5 param that matches no post" do
      it "returns 404" do
        get posts_path(md5: "00000000000000000000000000000000")
        expect(response).to have_http_status(:not_found)
      end

      it "doesn't crash when md5 param is a hash" do
        get posts_path, params: { md5: { "$eq" => "" } }
        expect(response).to have_http_status(:ok)
      end
    end

    context "when the search is too complex" do
      before { allow(Post).to receive(:tag_match).and_raise(OpenSearch::Transport::Transport::Errors::InternalServerError.new("time_exceeded_exception")) }

      it "returns 422 for HTML" do
        get posts_path
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns 422 for JSON" do
        get posts_path(format: :json)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "when the search exceeds the OpenSearch clause limit" do
      let(:error) { OpenSearch::Transport::Transport::Errors::BadRequest.new('[400] {"error":{"type":"query_shard_exception","reason":"failed to create query: maxClauseCount is set to 1024"}}') }

      before { allow(Post).to receive(:tag_match).and_raise(error) }

      it "returns 422 for HTML" do
        get posts_path
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "returns 422 for JSON" do
        get posts_path(format: :json)
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "does not write an exception log" do
        expect { get posts_path }.not_to change(ExceptionLog, :count)
      end
    end

    context "when OpenSearch rejects the search for another reason" do
      before { allow(Post).to receive(:tag_match).and_raise(OpenSearch::Transport::Transport::Errors::BadRequest.new("[400] parsing_exception")) }

      it "returns 500" do
        get posts_path(format: :json)
        expect(response).to have_http_status(:internal_server_error)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # GET /posts/count — approximate result count
  # ---------------------------------------------------------------------------

  describe "GET /posts/count" do
    # Post.tag_match hits OpenSearch. Stub it so these examples are self-contained
    # without requiring an indexed search engine.
    it "returns an approximate count as an anonymous user" do
      allow(Post).to receive(:tag_match).and_return(double(count_only: 42, count_capped?: false)) # rubocop:disable RSpec/VerifiedDoubles

      get count_posts_path(format: :json), params: { tags: "tagme" }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("count" => 42, "capped" => false)
    end

    it "flags capped results" do
      allow(Post).to receive(:tag_match).and_return(double(count_only: 240_001, count_capped?: true)) # rubocop:disable RSpec/VerifiedDoubles

      get count_posts_path(format: :json), params: { tags: "canid" }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("count" => 240_001, "capped" => true)
    end

    it "returns 400 for a non-string tags param" do
      get count_posts_path(format: :json), params: { tags: { "$eq" => "" } }
      expect(response).to have_http_status(:bad_request)
    end

    it "returns 422 when the tag limit is exceeded" do
      allow(Post).to receive(:tag_match).and_raise(TagQuery::CountExceededError)

      get count_posts_path(format: :json), params: { tags: "a b c" }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  # ---------------------------------------------------------------------------
  # GET /posts/:id — show
  # ---------------------------------------------------------------------------

  describe "GET /posts/:id" do
    let(:post) { create(:post) }

    it "offers Show all comments when the viewer's hidden comment is the only comment" do
      viewer = create(:user, show_hidden_comments: false)
      hidden = CurrentUser.scoped(viewer) { create(:hidden_comment, post: post) }
      expect(post.reload.public_comment_count).to eq(0)
      sign_in_as viewer
      get post_path(post)
      page = Nokogiri::HTML(response.body)
      expect(page.at_css("#comment-#{hidden.id}")).to be_nil
      expect(page.at_css("#threshold-comments-notice-for-#{post.id} a").text).to eq("Show all comments")

      get comments_post_path(post, format: :json)
      expect(response.parsed_body.fetch("html")).to include(%(id="comment-#{hidden.id}"))
      expect(hidden.reload.is_hidden?).to be(true)
      expect(viewer.reload.show_hidden_comments?).to be(false)
    end

    it "returns 200 for an existing post" do
      get post_path(post)
      expect(response).to have_http_status(:ok)
    end

    it "describes the post in the title and meta description" do
      create(:tag, name: "title_hero", category: TagCategory::MAPPING["character"])
      create(:tag, name: "title_fox", category: TagCategory::MAPPING["species"])
      tagged = create(:post, tag_string: "title_hero title_fox")
      get post_path(tagged)
      page = Nokogiri::HTML(response.body)
      expect(page.at_css("head > title").text).to eq("##{tagged.id} - title hero - #{Danbooru.config.app_name}")
      expect(page.at_css('meta[name="description"]')["content"]).to end_with(" image of title fox")
    end

    it "does not repeat the ID in the title when there are no tags to name" do
      post = create(:post, tag_string: "title_plain")
      get post_path(post)
      page = Nokogiri::HTML(response.body)
      expect(page.at_css("head > title").text).to eq("##{post.id} - #{Danbooru.config.app_name}")
      expect(page.at_css('meta[name="description"]')["content"]).to end_with(" image")
    end

    it "returns a JSON body containing the post id" do
      get post_path(post, format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("id" => post.id)
    end

    it "returns 404 for a non-existent post" do
      get post_path(id: 0)
      expect(response).to have_http_status(:not_found)
    end

    context "when the post was deleted without ever being flagged" do
      let(:deleted) { create(:post).tap { |p| p.delete!("Inferior version of another post") } }

      it "shows the deletion reason rather than a bare notice" do
        get post_path(deleted)
        expect(response.body).to include("Inferior version of another post")
      end

      it "offers the uploader a way to appeal" do
        uploader = User.find(deleted.uploader_id)
        sign_in_as uploader
        get post_path(deleted)
        expect(response.body).to include("Appeal Deletion")
        expect(response.body).to include(CGI.escapeHTML(new_appeal_path(qtype: "post_deletion", disp_id: deleted.current_deletion.id)))
      end
    end

    context "when the post is not visible due to lockdown" do
      before { allow(Security::Lockdown).to receive(:post_visible?).and_return(false) }

      it "redirects an anonymous visitor to the login page" do
        get post_path(post)
        expect(response).to redirect_to(new_session_path(url: post_path(post)))
      end

      it "returns 403 for a logged-in member" do
        sign_in_as create(:user)
        get post_path(post)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "with a legacy flash post" do
      let(:post) { create(:post, file_ext: "swf") }
      let(:content) { Nokogiri::HTML(response.body).at_css("#image-container") }

      before { get post_path(post) }

      it "offers a download link instead of embedding the file" do
        expect(content.css("object, embed")).to be_empty
        expect(content.at_css("a")["href"]).to eq(post.download_url)
      end
    end

    context "with a deleted non-media post viewed by staff" do
      let(:post) { create(:post, file_ext: "swf", is_deleted: true) }

      it "links to the protected file URL" do
        sign_in_as create(:admin_user)
        get post_path(post)
        link = Nokogiri::HTML(response.body).at_css("#image-container a")
        expect(link["href"]).to include("/deleted/").and include(post.md5).and include("auth=")
      end
    end

    context "with a pending flag" do
      # Members older than 3 days bypass the :REJ_NEWBIE throttle gate on post_flag creation.
      let(:flagger) { create(:user, created_at: 4.days.ago) }
      let(:uploader) { create(:user) }
      let(:post) { create(:post, uploader: uploader) }
      let(:html) { Nokogiri::HTML(response.body) }
      let(:notice) { html.at_css(".notice-flagged") }
      let(:statuses) { html.css(".post-sidebar-value .selectable").map { |node| node.text.strip } }

      before { CurrentUser.scoped(flagger) { create(:post_flag, post: post) } }

      {
        "anonymous visitors" => -> {},
        "an unrelated member" => -> { create(:user) },
      }.each do |label, viewer|
        it "hides the flag from #{label}" do
          user = instance_exec(&viewer)
          sign_in_as user if user
          get post_path(post)
          expect(response).to have_http_status(:ok)
          expect(notice).to be_nil
          expect(response.body).not_to include("flagged for review")
          expect(statuses).to include("Active")
          expect(statuses).not_to include("Flagged")
        end
      end

      {
        "staff" => -> { create(:janitor_user) },
        "a non-staff approver" => -> { create(:user, can_approve_posts: true) },
        "the flagger" => -> { flagger },
        "the uploader" => -> { uploader },
        "a linked artist" => -> {
          create(:user).tap do |linked|
            artist = create(:artist, linked_user_id: linked.id)
            post.update!(tag_string: "#{post.tag_string} #{artist.name}")
          end
        },
      }.each do |label, viewer|
        it "shows the flag to #{label}" do
          sign_in_as instance_exec(&viewer)
          get post_path(post)
          expect(notice.at_css("li[data-post-flag-id]").text).to include(post.flags.last.reason)
          expect(statuses).to include("Flagged")
          expect(html.at_css("a#flag")).to be_nil
        end
      end

      it "keeps the flag link for members who cannot see the flag" do
        sign_in_as create(:user)
        get post_path(post)
        expect(html.at_css("a#flag")).to be_present
      end

      context "when an artist on the post is on the avoid posting list" do
        before do
          artist = create(:artist)
          create(:avoid_posting, artist: artist)
          post.update!(tag_string: "#{post.tag_string} #{artist.name}")
        end

        it "hides the avoid posting notice along with the flag" do
          sign_in_as create(:user)
          get post_path(post)
          expect(html.at_css("#avoid-posting-notice")).to be_nil
        end

        it "shows the avoid posting notice to the uploader" do
          sign_in_as uploader
          get post_path(post)
          expect(html.at_css("#avoid-posting-notice")).to be_present
        end
      end
    end

    it "doesn't crash when pool_id is an array" do
      get post_path(post), params: { pool_id: ["49413"] }
      assert_response :success
    end

    it "doesn't crash when post_set_id is an array" do
      get post_path(post), params: { post_set_id: ["12345"] }
      assert_response :success
    end

    describe "artist subscribe banners" do
      let(:member) { create(:user) }
      let(:links) { Nokogiri::HTML(response.body).css("#post-artist-subscribe .subscribe-banner-name a") }
      let(:banners) { links.map { |link| link.xpath("text()").text.strip } }

      # Verified artists with low post counts, plus unlinked artists with high ones
      let!(:artist_post) do
        verified = Array.new(3) { |i| "verified#{i}_(artist)" }
        plain = Array.new(3) { |i| "plain#{i}_(artist)" }
        verified.each { |name| create(:artist, name: name, linked_user: create(:user)) }
        create(:artist, name: plain.first)
        counts = verified.each_with_index.to_h { |name, i| [name, (i + 1) * 10] }
        counts.merge!(plain.each_with_index.to_h { |name, i| [name, (i + 1) * 1000] })
        artist_post_with(counts)
      end

      def artist_post_with(counts)
        created = create(:post, tag_string: "#{counts.keys.join(' ')} solo")
        counts.each { |name, count| Tag.where(name: name).update_all(category: Tag.categories.artist, post_count: count) }
        created
      end

      it "shows verified artists first, then the artists with the most posts, up to the limit" do
        sign_in_as member
        get post_path(artist_post)
        expect(banners).to eq(%w[verified2_(artist) verified1_(artist) verified0_(artist) plain2_(artist) plain1_(artist)])
      end

      it "marks only the artists linked to the uploader with the chexagon icon" do
        Artist.find_by(name: "verified1_(artist)").update_columns(linked_user_id: artist_post.uploader_id)
        sign_in_as member
        get post_path(artist_post)
        expect(links.map { |link| link.at_css("svg.chexagon").present? }).to eq([false, true, false, false, false])
      end

      it "shows verified artists without the icon when the uploader is not linked to them" do
        sign_in_as member
        get post_path(artist_post)
        expect(links.css("svg.chexagon")).to be_empty
      end

      it "reflects the member's subscriptions" do
        sub = create(:tag_subscription, user: member, tag: Tag.find_by(name: "plain2_(artist)"))
        sign_in_as member
        get post_path(artist_post)
        doc = Nokogiri::HTML(response.body)
        expect(doc.css(%(a.tag-subscription-toggle[data-subscribed="true"])).pluck("href")).to eq([tag_subscription_path(sub)])
        expect(doc.css(%(a.tag-subscription-toggle[data-subscribed="false"])).size).to eq(4)
      end

      it "loads the subscriptions and the subscriber counts in one query each" do
        sign_in_as member
        queries = []
        callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?(%(FROM "tag_subscriptions")) }
        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get post_path(artist_post) }
        # The third is the sidebar's subscribed tag names
        expect(queries.size).to eq(3)
        expect(queries.count { |sql| sql.include?("COUNT(") }).to eq(1)
      end

      it "shows each artist's subscriber count" do
        create_list(:tag_subscription, 2, tag: Tag.find_by(name: "plain2_(artist)"))
        sign_in_as member
        get post_path(artist_post)
        counts = Nokogiri::HTML(response.body).css("#post-artist-subscribe .tag-subscriber-count")
        expect(counts.map(&:text)).to eq((["0 subscribers"] * 3) + ["2 subscribers", "0 subscribers"])
      end

      it "is hidden from anonymous users" do
        get post_path(artist_post)
        expect(response.body).not_to include("post-artist-subscribe")
      end

      it "is hidden from blocked users" do
        sign_in_as create(:banned_user)
        get post_path(artist_post)
        expect(response.body).not_to include("post-artist-subscribe")
      end

      it "is hidden on posts without artist tags" do
        sign_in_as member
        get post_path(create(:post, tag_string: "solo"))
        expect(response.body).not_to include("post-artist-subscribe")
      end

      it "is hidden on posts with only placeholder artist tags" do
        placeholder_post = artist_post_with("unknown_artist" => 5000)
        sign_in_as member
        get post_path(placeholder_post)
        expect(response.body).not_to include("post-artist-subscribe")
      end
    end

    describe "subscribed tag stars in the sidebar" do
      let(:member) { create(:user) }
      let(:starred_post) { create(:post, tag_string: "fox wolf") }
      let(:stars) { Nokogiri::HTML(response.body).css("li.tag-list-item a.tag-list-wiki.subscribed") }

      before { create(:tag_subscription, user: member, tag: Tag.find_by!(name: starred_post.tag_array.first)) }

      it "stars only the subscribed tags and keeps the wiki link" do
        subscribed = starred_post.tag_array.first
        sign_in_as member
        get post_path(starred_post)
        expect(stars.map { |a| a.ancestors("li").first["data-name"] }).to eq([subscribed])
        expect(stars.first["href"]).to eq(show_or_new_wiki_pages_path(title: subscribed))
        expect(stars.first["aria-label"]).to eq("Open wiki page for #{subscribed}.\nYou are subscribed to this tag.")
        expect(stars.first.text).to be_empty
      end

      it "shows no stars to anonymous users" do
        get post_path(starred_post)
        expect(stars).to be_empty
      end

      it "shows no stars to blocked users" do
        blocked = create(:banned_user)
        create(:tag_subscription, user: blocked, tag: Tag.find_by!(name: starred_post.tag_array.last))
        sign_in_as blocked
        get post_path(starred_post)
        expect(stars).to be_empty
      end
    end

    describe "disapprovals on a pending post" do
      let(:approver) { create(:approver_user) }
      let(:pending_post) { create(:pending_post) }
      let(:page) { Nokogiri::HTML(response.body) }

      before do
        sign_in_as approver
        allow(Danbooru.config.custom_configuration).to receive(:post_disapproval_reasons).and_return(
          [
            { key: "borderline_quality", label: "Borderline Quality", summary: "it does not meet the quality standards", quick: true },
            { key: "borderline_relevancy", label: "Borderline Relevancy", summary: "it is not relevant to the site", quick: true, default: true },
            { key: "potential_piracy", label: "Potential Piracy", summary: "it may be pirated content" },
            { key: "ai_generated", label: "AI Generated", summary: "it may be AI generated" },
            { key: "other", label: "Other" },
          ],
        )
      end

      it "tallies reasons that have a summary" do
        create_list(:post_disapproval, 2, post: pending_post, reason: "ai_generated")
        create(:post_disapproval, post: pending_post, reason: "potential_piracy")
        get post_path(pending_post)
        expect(response.body).to include("2 approvers believe it may be AI generated.")
        expect(response.body).to include("1 approver believes it may be pirated content.")
      end

      it "lists only disapprovals that have a message" do
        noted = create(:post_disapproval, post: pending_post, message: "seen on a paysite")
        blank = create(:post_disapproval, post: pending_post, message: "")
        get post_path(pending_post)
        bullets = page.css("#pending-approval-notice li").map(&:text)
        expect(bullets).to include(a_string_matching(/#{Regexp.escape(noted.user.pretty_name)}:\s+seen on a paysite/))
        expect(bullets).not_to include(a_string_including(blank.user.pretty_name))
      end

      it "shows the viewer's own reason by its label" do
        create(:post_disapproval, post: pending_post, user: approver, reason: "potential_piracy")
        get post_path(pending_post)
        expect(response.body).to include("<strong>Potential Piracy</strong>")
      end

      it "renders quick buttons only for reasons marked quick" do
        get post_path(pending_post)
        expect(page.css(".disapprove-post-link").pluck("data-reason")).to eq(%w[borderline_quality borderline_relevancy])
      end

      it "offers every configured reason in the dialog, preselecting the default" do
        get post_path(pending_post)
        options = page.css("#post_disapproval_reason option")
        expect(options.map { |o| [o.text, o["value"]] }).to eq(PostDisapproval.reason_options)
        expect(options.select { |o| o["selected"] }.pluck("value")).to eq(["borderline_relevancy"])
      end
    end
  end

  # ---------------------------------------------------------------------------
  # GET /posts/:id/show_seq — show_seq
  # ---------------------------------------------------------------------------

  describe "GET /posts/:id/show_seq" do
    let(:post) { create(:post) }

    it "returns 200 for an existing post" do
      get show_seq_post_path(post)
      expect(response).to have_http_status(:ok)
    end

    it "returns a JSON body containing the post id" do
      get show_seq_post_path(post, format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("id" => post.id)
    end

    context "when the post is not visible due to lockdown" do
      before { allow(Security::Lockdown).to receive(:post_visible?).and_return(false) }

      it "redirects an anonymous visitor to the login page" do
        get show_seq_post_path(post)
        expect(response).to redirect_to(new_session_path(url: show_seq_post_path(post)))
      end

      it "returns 403 for a logged-in member" do
        sign_in_as create(:user)
        get show_seq_post_path(post)
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # GET /posts/random — random
  # ---------------------------------------------------------------------------

  describe "GET /posts/random" do
    context "when at least one post exists" do
      let!(:post) { create(:post) }

      # Stub tag_match to avoid the transactional-fixtures / ES-index staleness
      # issue. (ES retains documents from rolled-back transactions; stale IDs
      # score higher than the fresh post and return nil when queried against the DB.)
      before { allow(Post).to receive(:tag_match).and_return(Post.where(id: post.id)) }

      it "redirects to a post page for HTML" do
        get random_posts_path
        expect(response).to have_http_status(:found)
        expect(response.location).to match(%r{/posts/\d+})
      end

      it "returns a post as JSON" do
        get random_posts_path(format: :json)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("id")
      end
    end

    context "when no posts match the tags param" do
      it "returns 404" do
        get random_posts_path(tags: "thisdoesnotexist_____")
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # PUT /posts/:id — update (member_only, ensure_lockdown_disabled)
  # ---------------------------------------------------------------------------

  describe "PUT /posts/:id" do
    let(:post) { create(:post) }
    let(:valid_params) { { post: { source: "https://example.com" } } }

    context "as anonymous" do
      it "redirects to the login page for HTML" do
        put post_path(post), params: valid_params
        expect(response).to redirect_to(new_session_path)
      end

      it "returns 403 for JSON" do
        put post_path(post, format: :json), params: valid_params
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "as a member" do
      let(:member) { create(:user) }

      before { sign_in_as member }

      it "redirects to the post page after a successful update" do
        put post_path(post), params: valid_params
        expect(response).to redirect_to(post_path(post))
      end

      it "returns the updated post as JSON" do
        put post_path(post, format: :json), params: valid_params
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("id" => post.id)
      end

      it "returns 422 with the errors as JSON when the update is rejected" do
        put post_path(post, format: :json), params: { post: { rating: "x" } }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body).to include("success" => false, "message" => "Rating must be s, q, or e", "errors" => { "rating" => ["must be s, q, or e"] })
        expect(post.reload.rating).not_to eq("x")
      end

      it "returns the post as JSON when it was saved but a metatag failed" do
        allow_any_instance_of(Post).to receive(:apply_post_metatags) { |record| record.errors.add(:base, "pool is full") } # rubocop:disable RSpec/AnyInstance
        put post_path(post, format: :json), params: valid_params
        expect(response).to have_http_status(:ok)
        expect(post.reload.source).to eq("https://example.com")
      end

      it "enqueues a tag vandalism check when tags change" do
        expect { put post_path(post), params: { post: { tag_string: "tagme" } } }
          .to enqueue_sidekiq_job(PostTagVandalismCheckJob)
      end

      it "does not enqueue a tag vandalism check when tags are unchanged" do
        expect { put post_path(post), params: valid_params }.not_to enqueue_sidekiq_job(PostTagVandalismCheckJob)
      end

      context "when the post edit throttle is exceeded" do
        before { allow(member).to receive(:can_post_edit_with_reason).and_return(:REJ_LIMITED) }

        it "returns 403 for HTML" do
          put post_path(post), params: valid_params
          expect(response).to have_http_status(:forbidden)
        end

        it "returns 403 for JSON" do
          put post_path(post, format: :json), params: valid_params
          expect(response).to have_http_status(:forbidden)
        end
      end

      context "when uploads are disabled" do
        before { allow(Security::Lockdown).to receive(:uploads_disabled?).and_return(true) }

        it "returns 403" do
          put post_path(post), params: valid_params
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    context "as staff when uploads are disabled" do
      before do
        sign_in_as create(:janitor_user)
        allow(Security::Lockdown).to receive(:uploads_disabled?).and_return(true)
      end

      it "succeeds — lockdown does not apply to staff" do
        put post_path(post), params: valid_params
        expect(response).to redirect_to(post_path(post))
      end
    end

    describe "permitted params by role" do
      context "as a regular member" do
        before { sign_in_as create(:user) }

        it "ignores is_rating_locked" do
          put post_path(post), params: { post: { is_rating_locked: true } }
          expect(post.reload.is_rating_locked).to be false
        end
      end

      context "as a privileged user" do
        before { sign_in_as create(:privileged_user) }

        it "allows setting is_rating_locked" do
          put post_path(post), params: { post: { is_rating_locked: true } }
          expect(post.reload.is_rating_locked).to be true
        end
      end

      context "as a janitor" do
        before { sign_in_as create(:janitor_user) }

        it "allows setting is_note_locked" do
          put post_path(post), params: { post: { is_note_locked: true } }
          expect(post.reload.is_note_locked).to be true
        end
      end

      context "as an admin" do
        before { sign_in_as create(:admin_user) }

        it "allows setting is_status_locked" do
          put post_path(post), params: { post: { is_status_locked: true } }
          expect(post.reload.is_status_locked).to be true
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # PUT /posts/:id/revert — revert (member_only, ensure_lockdown_disabled)
  # ---------------------------------------------------------------------------

  describe "PUT /posts/:id/revert" do
    let(:post) { create(:post) }

    context "as anonymous" do
      it "redirects to the login page" do
        put revert_post_path(post), params: { version_id: 1 }
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a member" do
      before { sign_in_as create(:user) }

      it "reverts the post to the given version and redirects" do
        version = post.versions.first
        put revert_post_path(post), params: { version_id: version.id }
        expect(response).to have_http_status(:found)
      end

      it "returns 204 for JSON" do
        put revert_post_path(post, format: :json), params: { version_id: post.versions.first.id }
        expect(response).to have_http_status(:no_content)
      end

      it "enqueues a tag vandalism check when the revert changes tags" do
        version = post.versions.first
        post.update!(tag_string: "tagme")
        expect { put revert_post_path(post), params: { version_id: version.id } }
          .to enqueue_sidekiq_job(PostTagVandalismCheckJob)
      end

      it "returns 403 and leaves the post alone when the version is hidden" do
        version = post.versions.first
        version.update_columns(is_hidden: true)
        post.update!(source: "https://clean.example.com")
        put revert_post_path(post), params: { version_id: version.id }
        expect(response).to have_http_status(:forbidden)
        expect(post.reload.source).to eq("https://clean.example.com")
      end

      it "returns 404 for a non-existent version id" do
        put revert_post_path(post), params: { version_id: 0 }
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "PUT /posts/:id/revert to a hidden version as staff" do
    it "reverts the post" do
      post = create(:post, source: "https://old.example.com")
      version = post.versions.first
      version.update_columns(is_hidden: true)
      post.update!(source: "https://new.example.com")
      sign_in_as create(:janitor_user)
      put revert_post_path(post), params: { version_id: version.id }
      expect(post.reload.source).to eq("https://old.example.com")
    end
  end

  # ---------------------------------------------------------------------------
  # PUT /posts/:id/copy_notes — copy_notes (member_only, ensure_lockdown_disabled)
  # ---------------------------------------------------------------------------

  describe "PUT /posts/:id/copy_notes" do
    let(:source_post) { create(:post) }
    let(:target_post) { create(:post) }

    context "as anonymous" do
      it "redirects to the login page" do
        put copy_notes_post_path(source_post), params: { other_post_id: target_post.id }
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a member" do
      before { sign_in_as create(:user) }

      context "when the source post has no notes" do
        it "returns 400 with an error body" do
          put copy_notes_post_path(source_post), params: { other_post_id: target_post.id }
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body).to include("success" => false, "message" => be_present, "errors" => be_present)
          expect(response.parsed_body["reason"]).to eq(response.parsed_body["message"])
        end
      end

      context "when copy_notes_to succeeds" do
        before do
          allow(Post).to receive(:find).and_call_original
          allow(Post).to receive(:find).with(source_post.id.to_s).and_return(source_post)
          allow(source_post).to receive(:copy_notes_to).and_return(true)
        end

        it "returns 204 no content" do
          put copy_notes_post_path(source_post, format: :json), params: { other_post_id: target_post.id }
          expect(response).to have_http_status(:no_content)
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # PUT /posts/:id/mark_as_translated — mark_as_translated (member_only, …)
  # ---------------------------------------------------------------------------

  describe "PUT /posts/:id/mark_as_translated" do
    let(:post) { create(:post) }

    context "as anonymous" do
      it "redirects to the login page" do
        put mark_as_translated_post_path(post), params: { post: { translated: "1" } }
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "as a member" do
      before { sign_in_as create(:user) }

      it "returns 422 with the errors as JSON when the update is rejected" do
        path = mark_as_translated_post_path(post, format: :json)
        allow(Danbooru.config.custom_configuration).to receive(:max_tags_per_post).and_return(0)
        put path, params: { post: { partially_translated: "0" } }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"]).to include("tag_string")
      end

      it "returns the updated post as JSON" do
        put mark_as_translated_post_path(post, format: :json), params: { post: { partially_translated: "1" } }
        expect(response.parsed_body["tags"]).to include("partially_translated", "translation_request")
      end

      it "redirects to the post page after marking as translated" do
        put mark_as_translated_post_path(post), params: { post: { translated: "1" } }
        expect(response).to redirect_to(post_path(post))
      end
    end
  end

  # ---------------------------------------------------------------------------
  # GET /posts/:id/update_iqdb — update_iqdb (admin_only, ensure_lockdown_disabled)
  # ---------------------------------------------------------------------------

  describe "GET /posts/:id/update_iqdb" do
    let(:post) { create(:post) }

    context "as anonymous" do
      it "redirects to the login page, preserving the return URL" do
        get update_iqdb_post_path(post)
        expect(response).to redirect_to(new_session_path(url: update_iqdb_post_path(post)))
      end
    end

    context "as a regular member" do
      before { sign_in_as create(:user) }

      it "returns 403" do
        get update_iqdb_post_path(post)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "as an admin" do
      before do
        sign_in_as create(:admin_user)
        allow(Post).to receive(:find).and_call_original
        allow(Post).to receive(:find).with(post.id.to_s).and_return(post)
        allow(post).to receive(:update_iqdb_async)
      end

      it "succeeds and redirects to the post page" do
        get update_iqdb_post_path(post)
        expect(response).to redirect_to(post_path(post))
      end
    end
  end
  # ---------------------------------------------------------------------------
  # POST /posts/:id/thumb_settings — thumb_settings (privileged)
  # ---------------------------------------------------------------------------

  describe "POST /posts/:id/thumb_settings" do
    let(:member) { create(:user) }
    let(:privileged) { create(:privileged_user) }
    let!(:video) { create(:post, file_ext: "mp4", duration: 10) }

    def update_timestamp(value, target: video, format: :json)
      post thumb_settings_post_path(target, format: format), params: { thumb_settings: { still_timestamp: value } }
    end

    def thumb_events
      PostEvent.where(action: PostEvent.actions[:thumb_settings_changed])
    end

    it "redirects anonymous to the login page" do
      update_timestamp("5", format: nil)
      expect(response).to redirect_to(new_session_path)
    end

    it "returns 403 for a member" do
      sign_in_as member
      update_timestamp("5")
      expect(response).to have_http_status(:forbidden)
      expect(video.reload.still_timestamp).to be_nil
    end

    context "as a privileged user" do
      before { sign_in_as privileged }

      it "saves the timestamp, queues new thumbnails and records an event" do
        expect { update_timestamp("00:05.5") }
          .to enqueue_sidekiq_job(UploadProcessingJob).with(video.id, "post")
          .and change(thumb_events, :count).by(1)
        expect(response).to have_http_status(:created)
        expect(video.reload.still_timestamp).to eq(5.5)
        expect(thumb_events.last.extra_data).to eq({ "settings" => { "still_timestamp" => 5.5 } })
      end

      it "redirects to the post over HTML" do
        update_timestamp("5", format: nil)
        expect(response).to redirect_to(post_path(video))
      end

      it "clamps the timestamp to the duration" do
        update_timestamp("1:00")
        expect(video.reload.still_timestamp).to eq(10)
      end

      it "removes the timestamp when blank" do
        video.update_columns(thumb_settings: { "still_timestamp" => 5 })
        update_timestamp("")
        expect(video.reload.still_timestamp).to be_nil
        expect(thumb_events.last.extra_data).to eq({ "settings" => { "still_timestamp" => nil } })
      end

      [
        ["the value is unchanged", 5, "5"],
        ["the change is under a millisecond", 5, "5.0001"],
        ["the clamped value is unchanged", 10, "99"],
        ["there was nothing to remove", nil, ""],
      ].each do |description, stored, submitted|
        it "returns 204 without saving when #{description}" do
          video.update_columns(thumb_settings: { "still_timestamp" => stored })
          expect { update_timestamp(submitted) }.not_to change(thumb_events, :count)
          expect(response).to have_http_status(:no_content)
          expect(UploadProcessingJob).not_to have_enqueued_sidekiq_job(video.id, "post")
        end
      end

      it "saves a change of one millisecond" do
        video.update_columns(thumb_settings: { "still_timestamp" => 1 })
        update_timestamp("1.001")
        expect(video.reload.still_timestamp).to eq(1.001)
      end

      it "keeps the timestamp when the request leaves it out" do
        video.update_columns(thumb_settings: { "still_timestamp" => 5 })
        post thumb_settings_post_path(video, format: :json), params: { thumb_settings: {} }, as: :json
        expect(video.reload.still_timestamp).to eq(5)
      end

      it "returns 422 for an invalid timestamp" do
        expect { update_timestamp("abc") }.not_to change(thumb_events, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["message"]).to include("Invalid timestamp")
      end

      it "sets a flash alert for an invalid timestamp over HTML" do
        update_timestamp("abc", format: nil)
        expect(flash[:alert]).to include("Invalid timestamp")
      end

      it "returns 422 for a post that is not a video" do
        update_timestamp("5", target: create(:post))
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["message"]).to include("only be changed on videos")
      end

      it "changes nothing on a post that is not a video over HTML" do
        image = create(:post)
        expect { update_timestamp("5", target: image, format: nil) }.not_to change(thumb_events, :count)
        expect(flash[:alert]).to include("only be changed on videos")
        expect(image.reload.thumb_settings).to be_nil
      end
    end

    [
      ["a privileged user", :privileged_user, "a deleted post", { is_deleted: true }],
      ["a privileged user", :privileged_user, "a status locked post", { is_status_locked: true }],
      ["an admin", :admin_user, "a status locked post", { is_status_locked: true }],
    ].each do |who, role, description, state|
      it "does not let #{who} change #{description}" do
        video.update_columns(state)
        sign_in_as create(role)
        expect { update_timestamp("5") }.not_to change(thumb_events, :count)
        expect(response).to have_http_status(:forbidden)
        expect(video.reload.thumb_settings).to be_nil
        expect(UploadProcessingJob).not_to have_enqueued_sidekiq_job(video.id, "post")
      end
    end

    it "lets staff change a deleted post" do
      video.update_columns(is_deleted: true)
      sign_in_as create(:janitor_user)
      update_timestamp("5")
      expect(response).to have_http_status(:created)
      expect(video.reload.still_timestamp).to eq(5)
    end

    describe "rate limit" do
      let(:limiter) { instance_double(RateLimiter, throttled?: true, hit!: 1) }

      before do
        allow(RateLimiter).to receive(:new).and_call_original
        allow(RateLimiter).to receive(:new).with(/\Apost_thumb_settings:/, limit: 4, period: 1.minute).and_return(limiter)
      end

      it "returns 429 for a throttled user" do
        sign_in_as privileged
        update_timestamp("5")
        expect(response).to have_http_status(:too_many_requests)
        expect(video.reload.still_timestamp).to be_nil
      end

      it "changes nothing for a throttled user over HTML" do
        sign_in_as privileged
        update_timestamp("5", format: nil)
        expect(flash[:alert]).to include("reached the limit")
        expect(video.reload.still_timestamp).to be_nil
      end

      it "does not apply to staff" do
        sign_in_as create(:janitor_user)
        update_timestamp("5")
        expect(response).to have_http_status(:created)
      end

      it "counts only requests that change something" do
        allow(limiter).to receive(:throttled?).and_return(false)
        sign_in_as privileged
        update_timestamp("")
        update_timestamp("5")
        expect(limiter).to have_received(:hit!).once
      end
    end
  end

  describe "GET /posts/:id thumbnail settings" do
    let(:target) { create(:post, file_ext: "mp4", duration: 10) }

    it "omits them on a post that is not a video" do
      sign_in_as create(:privileged_user)
      get post_path(create(:post))
      expect(response.body).not_to include("thumb-settings-post-link", 'id="thumb-settings-dialog"')
    end

    [
      %i[privileged_user is_deleted],
      %i[privileged_user is_status_locked],
      %i[admin_user is_status_locked],
    ].each do |role, flag|
      it "omits them for a #{role} when the video #{flag.to_s.tr('_', ' ')}" do
        target.update_columns(flag => true)
        sign_in_as create(role)
        get post_path(target)
        expect(response.body).not_to include("thumb-settings-post-link", 'id="thumb-settings-dialog"')
      end
    end

    it "renders them for staff on a deleted video" do
      target.update_columns(is_deleted: true)
      sign_in_as create(:janitor_user)
      get post_path(target)
      expect(response.body).to include('id="thumb-settings-post-link"', 'id="thumb-settings-dialog"')
    end

    it "renders the link and dialog for a privileged user" do
      sign_in_as create(:privileged_user)
      get post_path(target)
      expect(response.body).to include('id="thumb-settings-post-link"', 'id="thumb-settings-dialog"')
    end

    it "omits them for a member" do
      sign_in_as create(:user)
      get post_path(target)
      expect(response.body).not_to include("thumb-settings-post-link", 'id="thumb-settings-dialog"')
    end
  end

  # spec/support/openapi.rb checks these responses against openapi/openapi.yaml
  describe "GET /posts/:id.json thumb_settings documentation" do
    {
      "an image" => {},
      "a video without a timestamp" => { file_ext: "mp4", duration: 10 },
      "a video with a timestamp" => { file_ext: "mp4", duration: 10, still_timestamp: 5 },
    }.each do |description, attributes|
      it "matches for #{description}" do
        get post_path(create(:post, **attributes), format: :json)
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
