# frozen_string_literal: true

require "rails_helper"

RSpec.describe SitemapGeneratorJob do
  describe "#perform" do
    # The job's only OpenSearch call is `Post.tag_match("inpool:true order:hot")`.
    # The `posts_test` index is shared across parallel workers, so a concurrent
    # index rebuild can leave the `hotness` field transiently unmapped, making the
    # `order:hot` sort fail with a `[400] ... in order to sort on` error. Stub
    # tag_match (as other specs do) to keep this test off the shared index.
    # Dev and test share Redis DB 0; stub the write to leave the dev sitemap alone.
    let(:written) { {} }

    before do
      allow(Post).to receive(:tag_match).and_return(Post.none)
      allow(Cache.redis).to receive(:set) { |key, value| written[key] = value }
    end

    it "generates the sitemap without error" do
      expect { described_class.new.perform }.not_to raise_error
    end

    it "stores the gzipped sitemap in Redis" do
      described_class.new.perform

      key = "sitemap:#{Danbooru.config.hostname}:static.xml.gz"
      expect(written.keys).to eq([key])
      xml = ActiveSupport::Gzip.decompress(written[key])
      expect(xml).to include("<urlset").and include("/static/site_map")
    end

    it "leaves forum topics to the dynamic sitemaps" do
      category = create(:forum_category, can_view: UserLevel::ANONYMOUS)
      topic = CurrentUser.scoped(create(:user)) { create(:forum_topic, category_id: category.id, is_sticky: true) }

      described_class.new.perform

      xml = ActiveSupport::Gzip.decompress(written.fetch("sitemap:#{Danbooru.config.hostname}:static.xml.gz"))
      expect(xml).not_to include("/forum_topics/#{topic.id}")
    end

    describe "popular posts" do
      let(:uploader) { create(:user) }
      let(:xml) { ActiveSupport::Gzip.decompress(written.fetch("sitemap:#{Danbooru.config.hostname}:static.xml.gz")) }

      def popular_post(score: 1, **)
        CurrentUser.scoped(uploader) { create(:post, **) }.tap { |post| post.update_columns(score: score) }
      end

      it "lists the highest scoring posts first" do
        low = popular_post(score: 5)
        high = popular_post(score: 50)
        described_class.new.perform
        expect(xml.scan(%r{/posts/(\d+)<}).flatten.map(&:to_i)).to eq([high.id, low.id])
      end

      it "leaves out posts that anonymous users or search engines should not see" do
        hidden = [
          popular_post(hide_from_anonymous: true),
          popular_post(hide_from_search_engines: true),
          popular_post.tap { |post| post.update_columns(is_deleted: true) },
        ]
        shown = popular_post
        described_class.new.perform
        expect(xml).to include("/posts/#{shown.id}<").and include(shown.md5)
        hidden.each do |post|
          expect(xml).not_to include("/posts/#{post.id}<")
          expect(xml).not_to include(post.md5)
        end
      end
    end

    context "with an e926 profile" do
      include_context "with e926 site profile"

      def xml_for(hostname)
        ActiveSupport::Gzip.decompress(written.fetch("sitemap:#{hostname}:static.xml.gz"))
      end

      it "generates the primary sitemap and queues one job per profile" do
        expect { described_class.new.perform }.to enqueue_sidekiq_job(described_class).with("e926")
        expect(written.keys).to eq(["sitemap:#{Danbooru.config.hostname}:static.xml.gz"])
      end

      it "generates the e926 sitemap as e926" do
        safe_post = CurrentUser.scoped(create(:user)) { create(:post, rating: "s") }
        explicit_post = CurrentUser.scoped(create(:user)) { create(:post, rating: "e") }
        allow(PostSets::Popular).to receive(:new).and_wrap_original do |original, *args|
          set = original.call(*args)
          # Popular reads safe mode itself; record what it would have filtered
          allow(set).to receive(:posts) { Post.where(id: [safe_post.id, explicit_post.id]).then { |q| CurrentUser.safe_mode? ? q.where(rating: "s") : q } }
          set
        end

        expect { described_class.new.perform("e926") }.not_to enqueue_sidekiq_job(described_class)

        xml = xml_for("e926.net")
        expect(xml).to include("https://e926.net/static/site_map")
        expect(xml).to include("/posts/#{safe_post.id}").and include("static1.e926.net")
        expect(xml).not_to include("/posts/#{explicit_post.id}")
        expect(CurrentSite.id).to eq("e621")
      end

      it "skips an unknown site" do
        described_class.new.perform("bogus")
        expect(written).to be_empty
      end
    end
  end
end
