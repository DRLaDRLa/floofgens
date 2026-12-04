# frozen_string_literal: true

# Run BEFORE deploying the code that writes view_count (the mapping is `dynamic: false`).
# No reindex is needed: documents without the fields sort as 0 (see ElasticPostQueryBuilder::ORDER_TABLE).
module Fixes
  class AddOpensearchViewCountsMapping
    def self.run
      Post.document_store.client.indices.put_mapping(
        index: Post.document_store.index_name,
        body: {
          properties: {
            view_count: { type: "long" },
          },
        },
      )
    end
  end
end

Fixes::AddOpensearchViewCountsMapping.run
