# frozen_string_literal: true

require "rails_helper"

# `source:` must match regardless of case: DText search links lowercase their query, and documents
# indexed before sources were downcased keep their original case until a full reindex.
RSpec.describe Post do
  include_context "as admin"

  def source_search(query)
    Post.tag_match(query).records.to_a
  end

  # Writes a document the way it was indexed before sources were downcased.
  def index_with_original_case(post)
    legacy = post.as_indexed_json.merge(source: post.source_array)
    allow(post).to receive(:as_indexed_json).and_return(legacy)
    post.document_store.update_index(refresh: "true")
  end

  let!(:post) { create(:post, source: "https://twitter.com/Eipril_Foss/status/1") }

  it "matches a mixed-case source with a lowercase query" do
    expect(source_search("source:*eipril_foss*")).to contain_exactly(post)
  end

  it "matches a mixed-case source with a mixed-case query" do
    expect(source_search("source:*Eipril_Foss*")).to contain_exactly(post)
  end

  it "excludes mixed-case sources from a negated lowercase query" do
    other = create(:post, source: "https://example.com/other")
    expect(source_search("-source:*eipril_foss*")).to contain_exactly(other)
  end

  context "with a document indexed before sources were downcased" do
    before { index_with_original_case(post) }

    it "still matches a lowercase query" do
      expect(source_search("source:*eipril_foss*")).to contain_exactly(post)
    end

    it "still matches a differently-cased query" do
      expect(source_search("source:*EIPRIL_FOSS*")).to contain_exactly(post)
    end
  end
end
