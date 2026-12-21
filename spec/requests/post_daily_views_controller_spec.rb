# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostDailyViewsController do
  include_context "as member"

  let(:today) { PostView.today }

  describe "GET /post_daily_views" do
    context "as anonymous" do
      it "renders successfully when nothing has been viewed" do
        get post_daily_views_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("No views found for this day.")
      end

      it "shows today by default, with a link to the all time listing" do
        view = create(:post_daily_view, viewed_on: today, view_count: 1234)
        get post_daily_views_path
        expect(response.body).to include(today.to_s, "post ##{view.post_id}", "1,234", post_view_counts_path)
      end

      it "lists the most viewed posts of the day first, newest post first on ties" do
        low = create(:post_daily_view, viewed_on: today, view_count: 5)
        high = create(:post_daily_view, viewed_on: today, view_count: 50)
        tied = create(:post_daily_view, viewed_on: today, view_count: 5)

        get post_daily_views_path(format: :json)

        expect(response.parsed_body.pluck("post_id")).to eq([high.post_id, tied.post_id, low.post_id])
      end

      it "returns only the expected JSON fields" do
        create(:post_daily_view, viewed_on: today)
        get post_daily_views_path(format: :json)
        expect(response.parsed_body.first.keys).to contain_exactly("post_id", "viewed_on", "view_count")
      end

      it "returns only the expected JSON fields for a search" do
        view = create(:post_daily_view, viewed_on: today)
        get post_daily_views_path(format: :json, params: { search: { post_id: view.post.id } })
        expect(response.parsed_body.first.keys).to contain_exactly("rank", "post_id", "viewed_on", "view_count")
      end

      it "returns only the requested day" do
        wanted = create(:post_daily_view, viewed_on: today - 1)
        create(:post_daily_view, viewed_on: today)

        get post_daily_views_path(format: :json, day: (today - 1).to_s)

        expect(response.parsed_body.pluck("post_id")).to eq([wanted.post_id])
      end

      it "falls back to today for an invalid day" do
        current = create(:post_daily_view, viewed_on: today)
        create(:post_daily_view, viewed_on: today - 1)

        get post_daily_views_path(format: :json, day: "not-a-day")

        expect(response.parsed_body.pluck("post_id")).to eq([current.post_id])
      end

      it "numbers the rows from 1 and shows the day's views" do
        create(:post_daily_view, viewed_on: today, view_count: 7)
        get post_daily_views_path
        expect(rank_cells).to eq(%w[1])
        expect(response.parsed_body.css("td.post-views-views-row").map { |cell| cell.text.strip }).to eq(%w[7])
      end

      it "has no next day to go to while viewing today" do
        get post_daily_views_path

        nav = response.parsed_body.at_css(".post-daily-views-nav")
        expect(nav.css("a").size).to eq(1)
        expect(nav.at_css("a").text).to include("Previous")
        expect(nav.at_css("span.disabled").text).to include("Next")
      end

      it "links to the next day while viewing an earlier day" do
        get post_daily_views_path, params: { day: (today - 3).to_s }

        links = response.parsed_body.css(".post-daily-views-nav a").to_h do |link|
          [link.text.include?("Previous") ? :previous : :next, Rack::Utils.parse_query(URI(link["href"]).query)["day"]]
        end
        expect(links).to eq(previous: (today - 4).to_s, next: (today - 2).to_s)
      end

      it "shows no views for a day in the future" do
        create(:post_daily_view, viewed_on: today)
        get post_daily_views_path, params: { day: (today + 5).to_s }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("No views found for this day.")
      end

      it "falls back to today for a date that doesn't exist" do
        current = create(:post_daily_view, viewed_on: today)
        create(:post_daily_view, viewed_on: today - 1)

        get post_daily_views_path(format: :json), params: { day: "2026-02-30" }

        expect(response.parsed_body.pluck("post_id")).to eq([current.post_id])
      end

      it "rejects an invalid limit" do
        get post_daily_views_path(format: :json), params: { limit: "abc" }
        expect(response).to have_http_status(:gone)

        get post_daily_views_path(format: :json), params: { limit: Danbooru.config.max_per_page + 1 }
        expect(response).to have_http_status(:gone)
      end

      it "rejects an invalid page" do
        get post_daily_views_path(format: :json), params: { page: "0" }
        expect(response).to have_http_status(:gone)

        get post_daily_views_path(format: :json), params: { page: "abc" }
        expect(response).to have_http_status(:gone)
      end

      context "after a post was expunged" do
        include_context "as admin"

        let!(:top) { create(:post_daily_view, viewed_on: today, view_count: 100) }
        let!(:middle) { create(:post_daily_view, viewed_on: today, view_count: 50) }
        let!(:bottom) { create(:post_daily_view, viewed_on: today, view_count: 10) }

        it "no longer lists the post" do
          top.post.expunge!

          get post_daily_views_path(format: :json)

          expect(response.parsed_body.pluck("post_id")).to eq([middle.post_id, bottom.post_id])
        end

        it "moves the posts below it up a rank" do
          top.post.expunge!

          get post_daily_views_path

          expect(rank_cells).to eq(%w[1 2])
        end

        it "removes the post's views of other days too" do
          create(:post_daily_view, post: top.post, viewed_on: today - 1, view_count: 3)
          top.post.expunge!

          get post_daily_views_path(format: :json), params: { day: (today - 1).to_s }

          expect(response.parsed_body).to eq([])
        end

        it "shows nothing when searching for the post" do
          top.post.expunge!

          get post_daily_views_path, params: { search: { post_id: top.post_id } }

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No views found for this day.")
        end

        it "keeps ranking the others by their own views when searching" do
          top.post.expunge!

          get post_daily_views_path, params: { search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[2])
        end

        it "no longer lists the post when searching by its tags" do
          tag = top.post.tag_array.grep(/\Afactory_tag_/).first
          top.post.expunge!

          get post_daily_views_path(format: :json), params: { search: { post_tags_match: tag } }

          expect(response.parsed_body).to eq([])
        end

        it "keeps listing a soft-deleted post when searching by its tags" do
          tag = top.post.tag_array.grep(/\Afactory_tag_/).first
          top.post.delete!("Test deletion reason")

          get post_daily_views_path(format: :json), params: { search: { post_tags_match: tag } }

          expect(response.parsed_body.pluck("post_id")).to eq([top.post_id])
        end

        it "keeps listing a post that was only soft-deleted" do
          top.post.delete!("Test deletion reason")

          get post_daily_views_path(format: :json)

          expect(response.parsed_body.pluck("post_id")).to eq([top.post_id, middle.post_id, bottom.post_id])
        end
      end

      it "paginates" do
        create_list(:post_daily_view, 3, viewed_on: today)
        get post_daily_views_path(format: :json, limit: 2, page: 2)
        expect(response.parsed_body.size).to eq(1)
      end

      it "numbers the rows across pages when not searching" do
        3.times { |i| create(:post_daily_view, viewed_on: today, view_count: 100 - i) }

        get post_daily_views_path, params: { limit: 1, page: 2 }

        expect(response).to have_http_status(:ok)
        expect(rank_cells).to eq(%w[2])
      end

      it "ends at the last numbered page instead of switching to sequential pages" do
        allow(PostView).to receive(:max_rank).and_return(2)
        4.times { |i| create(:post_daily_view, viewed_on: today, view_count: 100 - i) }

        get post_daily_views_path, params: { limit: 1, page: 2 }
        expect(response).to have_http_status(:ok)

        page = response.parsed_body
        expect(rank_cells).to eq(%w[2])
        expect(page.at_css("nav.pagination")["class"]).to include("numbered")
        expect(Rack::Utils.parse_query(URI(page.at_css("a#paginator-prev")["href"]).query)["page"]).to eq("1")
        expect(page.at_css("a#paginator-next")).to be_nil
      end

      it "rejects pages beyond the maximum rank" do
        allow(PostView).to receive(:max_rank).and_return(2)
        create_list(:post_daily_view, 3, viewed_on: today)

        get post_daily_views_path(format: :json), params: { limit: 1, page: 3 }

        expect(response).to have_http_status(:gone)
        expect(response.body).to include("You cannot go beyond page 2")
      end

      it "rejects sequential pages" do
        get post_daily_views_path, params: { page: "b123" }
        expect(response).to have_http_status(:gone)

        get post_daily_views_path(format: :json), params: { page: "a123" }
        expect(response).to have_http_status(:gone)
      end

      context "when searching by tags" do
        def view_with(tags, count)
          create(:post_daily_view, post: create(:post, tag_string: tags), viewed_on: today, view_count: count)
        end

        let!(:first) { view_with("viewtag_x viewtag_a", 100) }
        let!(:second) { view_with("viewtag_y", 50) }
        let!(:third) { view_with("viewtag_x viewtag_b", 30) }
        let!(:fourth) { view_with("viewtag_x viewtag_y", 10) }

        def listed_post_ids(tags, **params)
          get post_daily_views_path(format: :json), params: (tags.present? ? { search: { post_tags_match: tags } } : {}).merge(params)
          response.parsed_body.pluck("post_id")
        end

        def listed_ranks(tags, **params)
          get post_daily_views_path, params: (tags.present? ? { search: { post_tags_match: tags } } : {}).merge(params)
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
          get post_daily_views_path(format: :json), params: { search: { post_tags_match: "viewtag_y -viewtag_x" } }

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body.size).to eq(1)
          expect(response.parsed_body.first.keys).to contain_exactly("rank", "post_id", "viewed_on", "view_count")
        end

        it "shows nothing when no post matches" do
          get post_daily_views_path, params: { search: { post_tags_match: "viewtag_missing" } }

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No views found for this day.")
        end

        it "can be combined with a post id" do
          get post_daily_views_path, params: { search: { post_tags_match: "viewtag_x", post_id: third.post_id } }
          expect(rank_cells).to eq(%w[3])

          get post_daily_views_path, params: { search: { post_tags_match: "viewtag_x", post_id: second.post_id } }
          expect(response.body).to include("No views found for this day.")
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
          get post_daily_views_path, params: { page: "b123", search: { post_tags_match: "viewtag_x" } }
          expect(response).to have_http_status(:gone)
        end

        it "offers the tags in the search form" do
          get post_daily_views_path

          expect(response.parsed_body.at_css("input[name='search[post_tags_match]']")).to be_present
        end

        it "only considers the requested day" do
          create(:post_daily_view, post: create(:post, tag_string: "viewtag_x"), viewed_on: today - 1, view_count: 7)

          get post_daily_views_path, params: { day: (today - 1).to_s, search: { post_tags_match: "viewtag_x" } }

          expect(rank_cells).to eq(%w[1])
        end

        it "keeps the tags in the day links" do
          get post_daily_views_path, params: { day: (today - 3).to_s, page: "2", search: { post_tags_match: "viewtag_x" } }

          queries = response.parsed_body.css(".post-daily-views-nav a").map { |link| Rack::Utils.parse_nested_query(URI(link["href"]).query) }
          expect(queries).to all(include("search" => { "post_tags_match" => "viewtag_x" }))
          expect(queries.size).to eq(2)
        end
      end

      context "when searching for a post" do
        let!(:top) { create(:post_daily_view, viewed_on: today, view_count: 100) }
        let!(:middle) { create(:post_daily_view, viewed_on: today, view_count: 50) }
        let!(:bottom) { create(:post_daily_view, viewed_on: today, view_count: 10) }

        it "shows the rank of the post within the day" do
          get post_daily_views_path, params: { search: { post_id: middle.post_id } }

          expect(response).to have_http_status(:ok)
          expect(rank_cells).to eq(%w[2])
          expect(response.body).to include("post ##{middle.post_id}")
          expect(response.body).not_to include("post ##{top.post_id}")
        end

        it "uses the same rank as the unfiltered listing" do
          get post_daily_views_path(format: :json)
          listing = response.parsed_body.pluck("post_id")

          ranks = listing.map do |post_id|
            get post_daily_views_path, params: { search: { post_id: post_id } }
            rank_cells.sole
          end

          expect(ranks).to eq(%w[1 2 3])
        end

        it "breaks ties with the newest post first" do
          tied = create(:post_daily_view, viewed_on: today, view_count: 50)

          get post_daily_views_path, params: { search: { post_id: tied.post_id } }
          expect(rank_cells).to eq(%w[2])

          get post_daily_views_path, params: { search: { post_id: middle.post_id } }
          expect(rank_cells).to eq(%w[3])
        end

        it "ranks within the requested day only" do
          yesterday_top = create(:post_daily_view, viewed_on: today - 1, view_count: 30)
          yesterday_other = create(:post_daily_view, viewed_on: today - 1, view_count: 20)

          get post_daily_views_path, params: { day: (today - 1).to_s, search: { post_id: yesterday_other.post_id } }

          expect(rank_cells).to eq(%w[2])
          expect(response.body).not_to include("post ##{yesterday_top.post_id}")
        end

        it "returns only that post as JSON" do
          get post_daily_views_path(format: :json), params: { search: { post_id: middle.post_id } }

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body).to eq([{ "rank" => 2, "post_id" => middle.post_id, "viewed_on" => today.to_s, "view_count" => 50 }])
        end

        it "shows nothing for a post that wasn't viewed on that day" do
          other_day = create(:post_daily_view, viewed_on: today - 1)

          get post_daily_views_path, params: { search: { post_id: other_day.post_id } }

          expect(response).to have_http_status(:ok)
          expect(response.body).to include("No views found for this day.")
        end

        it "doesn't search for a list of posts" do
          get post_daily_views_path(format: :json), params: { search: { post_id: "#{top.post_id},#{bottom.post_id}" } }
          expect(response.parsed_body.pluck("post_id")).to eq([top.post_id])
        end

        it "shows the exact rank while the post is within the maximum rank" do
          allow(PostView).to receive(:max_rank).and_return(5)

          get post_daily_views_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[3])
        end

        it "shows the exact rank when the post is exactly at the maximum rank" do
          allow(PostView).to receive(:max_rank).and_return(3)

          get post_daily_views_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[3])
        end

        it "shows the maximum rank with a plus once the post ranks beyond it" do
          allow(PostView).to receive(:max_rank).and_return(3)
          create(:post_daily_view, viewed_on: today, view_count: 200)

          get post_daily_views_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(response).to have_http_status(:ok)
          expect(rank_cells).to eq(%w[3+])
        end

        it "doesn't count past the maximum rank when the post ranks far beyond it" do
          allow(PostView).to receive(:max_rank).and_return(2)
          2.times { create(:post_daily_view, viewed_on: today, view_count: 200) }

          get post_daily_views_path, params: { limit: 1, search: { post_id: bottom.post_id } }

          expect(rank_cells).to eq(%w[2+])
        end

        it "rejects sequential pages" do
          get post_daily_views_path, params: { page: "b123", search: { post_id: top.post_id } }
          expect(response).to have_http_status(:gone)
        end
      end

      it "drops the page from the day links but keeps the search" do
        get post_daily_views_path, params: { day: "2026-01-15", page: "2", search: { post_id: "5" } }
        expect(response).to have_http_status(:ok)

        queries = response.parsed_body.css(".post-daily-views-nav a").map { |link| Rack::Utils.parse_nested_query(URI(link["href"]).query) }
        expect(queries).to eq([
          { "day" => "2026-01-14", "search" => { "post_id" => "5" } },
          { "day" => "2026-01-16", "search" => { "post_id" => "5" } },
        ])
      end

      describe "the search form" do
        it "only offers the post id" do
          get post_daily_views_path

          page = response.parsed_body
          expect(page.at_css("input[name='search[post_id]']")).to be_present
          expect(page.at_css("input[name='search[id]']")).to be_nil
        end

        it "keeps the viewed day when searching" do
          get post_daily_views_path, params: { day: (today - 1).to_s }

          expect(response.parsed_body.at_css("form input[type='hidden'][name='day']")["value"]).to eq((today - 1).to_s)
        end
      end
    end
  end

  # The text of every rank cell of the listing, in order.
  def rank_cells
    response.parsed_body.css("td.post-views-rank-row").map { |cell| cell.text.strip }
  end
end
