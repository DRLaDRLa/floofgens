# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewCountsController do
  include_context "as member"

  describe "GET /post_view_counts" do
    context "as staff" do
      it "shows the Redis memory usage" do
        allow(PostView).to receive(:redis_memory_usage_str).and_return("1M / 2M")
        sign_in_as create(:admin_user)

        get post_view_counts_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Redis memory usage: 1M / 2M")
      end
    end

    context "as anonymous" do
      it "renders successfully when nothing has been viewed" do
        get post_view_counts_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("No views found.")
      end

      it "lists posts with their rank and view count" do
        stat = create(:post_view_count, total_views: 1234)
        get post_view_counts_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("post ##{stat.post_id}", "1,234")
      end

      it "links to the daily listing" do
        get post_view_counts_path
        expect(response.body).to include(post_daily_views_path)
      end

      it "lists the most viewed posts first, newest post first on ties" do
        low = create(:post_view_count, total_views: 5)
        high = create(:post_view_count, total_views: 50)
        tied = create(:post_view_count, total_views: 5)

        get post_view_counts_path(format: :json)

        expect(response.parsed_body.pluck("post_id")).to eq([high.post_id, tied.post_id, low.post_id])
      end

      it "returns only the expected JSON fields" do
        create(:post_view_count)
        get post_view_counts_path(format: :json)
        expect(response.parsed_body.first.keys).to contain_exactly("post_id", "total_views", "index_dirty")
      end

      it "returns only the expected JSON fields for a search" do
        view = create(:post_view_count)
        get post_view_counts_path(format: :json, params: { search: { post_id: view.post.id } })
        expect(response.parsed_body.first.keys).to contain_exactly("rank", "post_id", "total_views", "index_dirty")
      end

      it "numbers the rows from 1" do
        create(:post_view_count, total_views: 7)
        get post_view_counts_path
        expect(rank_cells).to eq(%w[1])
        expect(response.parsed_body.css("td.post-views-views-row").map { |cell| cell.text.strip }).to eq(%w[7])
      end

      it "doesn't show the Redis memory usage" do
        allow(PostView).to receive(:redis_memory_usage_str).and_return("1M / 2M")

        get post_view_counts_path

        expect(response.body).not_to include("Redis memory usage")
        expect(PostView).not_to have_received(:redis_memory_usage_str)
      end

      it "rejects an invalid limit" do
        get post_view_counts_path(format: :json), params: { limit: "abc" }
        expect(response).to have_http_status(:gone)

        get post_view_counts_path(format: :json), params: { limit: Danbooru.config.max_per_page + 1 }
        expect(response).to have_http_status(:gone)
      end

      it "rejects an invalid page" do
        get post_view_counts_path(format: :json), params: { page: "0" }
        expect(response).to have_http_status(:gone)

        get post_view_counts_path(format: :json), params: { page: "abc" }
        expect(response).to have_http_status(:gone)
      end

      context "after a post was expunged" do
        include_context "as admin"

        let!(:top) { create(:post_view_count, total_views: 100) }
        let!(:middle) { create(:post_view_count, total_views: 50) }
        let!(:bottom) { create(:post_view_count, total_views: 10) }

        it "no longer lists the post" do
          top.post.expunge!

          get post_view_counts_path(format: :json)

          expect(response.parsed_body.pluck("post_id")).to eq([middle.post_id, bottom.post_id])
        end

        it "moves the posts below it up a rank" do
          top.post.expunge!

          get post_view_counts_path

          expect(rank_cells).to eq(%w[1 2])
        end

        it "shows nothing when searching for the post" do
          top.post.expunge!

          get post_view_counts_path, params: { search: { post_id: top.post_id } }

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No views found.")
        end

        it "keeps ranking the others by their own views when searching" do
          top.post.expunge!

          get post_view_counts_path, params: { search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[2])
        end

        it "no longer lists the post when searching by its tags" do
          tag = top.post.tag_array.grep(/\Afactory_tag_/).first
          top.post.expunge!

          get post_view_counts_path(format: :json), params: { search: { post_tags_match: tag } }

          expect(response.parsed_body).to eq([])
        end

        it "keeps listing a soft-deleted post when searching by its tags" do
          tag = top.post.tag_array.grep(/\Afactory_tag_/).first
          top.post.delete!("Test deletion reason")

          get post_view_counts_path(format: :json), params: { search: { post_tags_match: tag } }

          expect(response.parsed_body.pluck("post_id")).to eq([top.post_id])
        end

        it "keeps listing a post that was only soft-deleted" do
          top.post.delete!("Test deletion reason")

          get post_view_counts_path(format: :json)

          expect(response.parsed_body.pluck("post_id")).to eq([top.post_id, middle.post_id, bottom.post_id])
        end
      end

      it "paginates" do
        create_list(:post_view_count, 3)
        get post_view_counts_path(format: :json, limit: 2, page: 2)
        expect(response.parsed_body.size).to eq(1)
      end

      it "numbers the rows across pages when not searching" do
        3.times { |i| create(:post_view_count, total_views: 100 - i) }

        get post_view_counts_path, params: { limit: 1, page: 2 }

        expect(response).to have_http_status(:ok)
        expect(rank_cells).to eq(%w[2])
      end

      it "ends at the last numbered page instead of switching to sequential pages" do
        allow(PostView).to receive(:max_rank).and_return(2)
        4.times { |i| create(:post_view_count, total_views: 100 - i) }

        get post_view_counts_path, params: { limit: 1, page: 2 }
        expect(response).to have_http_status(:ok)

        page = response.parsed_body
        expect(rank_cells).to eq(%w[2])
        expect(page.at_css("nav.pagination")["class"]).to include("numbered")
        expect(Rack::Utils.parse_query(URI(page.at_css("a#paginator-prev")["href"]).query)["page"]).to eq("1")
        expect(page.at_css("a#paginator-next")).to be_nil
      end

      it "rejects pages beyond the maximum rank" do
        allow(PostView).to receive(:max_rank).and_return(2)
        create_list(:post_view_count, 3)

        get post_view_counts_path(format: :json), params: { limit: 1, page: 3 }

        expect(response).to have_http_status(:gone)
        expect(response.body).to include("You cannot go beyond page 2")
      end

      it "rejects sequential pages" do
        get post_view_counts_path, params: { page: "b123" }
        expect(response).to have_http_status(:gone)

        get post_view_counts_path(format: :json), params: { page: "a123" }
        expect(response).to have_http_status(:gone)
      end

      context "when searching by tags" do
        def view_with(tags, count)
          create(:post_view_count, post: create(:post, tag_string: tags), total_views: count)
        end

        let!(:first) { view_with("viewtag_x viewtag_a", 100) }
        let!(:second) { view_with("viewtag_y", 50) }
        let!(:third) { view_with("viewtag_x viewtag_b", 30) }
        let!(:fourth) { view_with("viewtag_x viewtag_y", 10) }

        def listed_post_ids(tags, **params)
          get post_view_counts_path(format: :json), params: (tags.present? ? { search: { post_tags_match: tags } } : {}).merge(params)
          response.parsed_body.pluck("post_id")
        end

        def listed_ranks(tags, **params)
          get post_view_counts_path, params: (tags.present? ? { search: { post_tags_match: tags } } : {}).merge(params)
          rank_cells
        end

        it "lists every matching post, each with its overall rank" do
          expect(listed_post_ids("viewtag_x")).to eq([first, third, fourth].map(&:post_id))
          expect(listed_ranks("viewtag_x")).to eq(%w[1 3 4])
        end

        it "requires all the tags" do
          expect(listed_post_ids("viewtag_x viewtag_y")).to eq([fourth.post_id])
          expect(listed_ranks("viewtag_x viewtag_y")).to eq(%w[4])
        end

        it "supports excluding tags" do
          expect(listed_post_ids("viewtag_x -viewtag_a")).to eq([third, fourth].map(&:post_id))
          expect(listed_ranks("viewtag_x -viewtag_a")).to eq(%w[3 4])
        end

        it "supports alternatives" do
          expect(listed_ranks("~viewtag_a ~viewtag_y")).to eq(%w[1 2 4])
        end

        it "returns only the views fields as JSON" do
          get post_view_counts_path(format: :json), params: { search: { post_tags_match: "viewtag_y -viewtag_x" } }

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body.size).to eq(1)
          expect(response.parsed_body.first.keys).to contain_exactly("rank", "post_id", "total_views", "index_dirty")
        end

        it "shows nothing when no post matches" do
          get post_view_counts_path, params: { search: { post_tags_match: "viewtag_missing" } }

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No views found.")
        end

        it "can be combined with a post id" do
          get post_view_counts_path, params: { search: { post_tags_match: "viewtag_x", post_id: third.post_id } }
          expect(rank_cells).to eq(%w[3])

          get post_view_counts_path, params: { search: { post_tags_match: "viewtag_x", post_id: second.post_id } }
          expect(response.body).to include("No views found.")
        end

        it "numbers the rows by the listing when the tags are blank" do
          expect(listed_ranks("")).to eq(%w[1 2 3 4])
        end

        it "paginates the matches and keeps their overall ranks" do
          expect(listed_ranks("viewtag_x", limit: 2, page: 1)).to eq(%w[1 3])
          expect(listed_ranks("viewtag_x", limit: 2, page: 2)).to eq(%w[4])
        end

        it "shows the maximum rank with a plus on the rows beyond it" do
          allow(PostView).to receive(:max_rank).and_return(2)

          expect(listed_ranks("viewtag_x", limit: 2)).to eq(%w[1 2+])
        end

        it "shows the exact rank of a row at the maximum rank, and a plus only beyond it" do
          allow(PostView).to receive(:max_rank).and_return(3)

          expect(listed_ranks("viewtag_x", limit: 3)).to eq(%w[1 3 3+])
        end

        it "rejects sequential pages" do
          get post_view_counts_path, params: { page: "b123", search: { post_tags_match: "viewtag_x" } }
          expect(response).to have_http_status(:gone)
        end

        it "offers the tags in the search form" do
          get post_view_counts_path

          expect(response.parsed_body.at_css("input[name='search[post_tags_match]']")).to be_present
        end
      end

      context "when searching for a post" do
        let!(:top) { create(:post_view_count, total_views: 100) }
        let!(:middle) { create(:post_view_count, total_views: 50) }
        let!(:bottom) { create(:post_view_count, total_views: 10) }

        it "shows the overall rank of the post" do
          get post_view_counts_path, params: { search: { post_id: middle.post_id } }

          expect(response).to have_http_status(:ok)
          expect(rank_cells).to eq(%w[2])
          expect(response.body).to include("post ##{middle.post_id}")
          expect(response.body).not_to include("post ##{top.post_id}")
        end

        it "uses the same rank as the unfiltered listing" do
          get post_view_counts_path(format: :json)
          listing = response.parsed_body.pluck("post_id")

          ranks = listing.map do |post_id|
            get post_view_counts_path, params: { search: { post_id: post_id } }
            rank_cells.sole
          end

          expect(ranks).to eq(%w[1 2 3])
        end

        it "breaks ties with the newest post first" do
          tied = create(:post_view_count, total_views: 50)

          get post_view_counts_path, params: { search: { post_id: tied.post_id } }
          expect(rank_cells).to eq(%w[2])

          get post_view_counts_path, params: { search: { post_id: middle.post_id } }
          expect(rank_cells).to eq(%w[3])
        end

        it "returns only that post as JSON" do
          get post_view_counts_path(format: :json), params: { search: { post_id: middle.post_id } }

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body).to eq([{ "rank" => 2, "post_id" => middle.post_id, "total_views" => 50, "index_dirty" => false }])
        end

        it "shows nothing for a post that was never viewed" do
          get post_view_counts_path, params: { search: { post_id: create(:post).id } }

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No views found.")
        end

        it "doesn't search for a list of posts" do
          get post_view_counts_path(format: :json), params: { search: { post_id: "#{top.post_id},#{bottom.post_id}" } }
          expect(response.parsed_body.pluck("post_id")).to eq([top.post_id])
        end

        it "shows the exact rank while the post is within the maximum rank" do
          allow(PostView).to receive(:max_rank).and_return(5)

          get post_view_counts_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[3])
        end

        it "shows the exact rank when the post is exactly at the maximum rank" do
          allow(PostView).to receive(:max_rank).and_return(3)

          get post_view_counts_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[3])
        end

        it "shows the maximum rank with a plus once the post ranks beyond it" do
          allow(PostView).to receive(:max_rank).and_return(3)
          create(:post_view_count, total_views: 200)

          get post_view_counts_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(response).to have_http_status(:ok)
          expect(rank_cells).to eq(%w[3+])
        end

        it "doesn't count past the maximum rank when the post ranks far beyond it" do
          allow(PostView).to receive(:max_rank).and_return(2)
          2.times { create(:post_view_count, total_views: 200) }

          get post_view_counts_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[2+])
        end

        it "rejects sequential pages" do
          get post_view_counts_path, params: { page: "b123", search: { post_id: top.post_id } }
          expect(response).to have_http_status(:gone)
        end
      end

      describe "the search form" do
        it "only offers the post id" do
          get post_view_counts_path

          page = response.parsed_body
          expect(page.at_css("input[name='search[post_id]']")).to be_present
          expect(page.at_css("input[name='search[id]']")).to be_nil
        end
      end
    end
  end

  # The text of every rank cell of the listing, in order.
  def rank_cells
    response.parsed_body.css("td.post-views-rank-row").map { |cell| cell.text.strip }
  end
end
