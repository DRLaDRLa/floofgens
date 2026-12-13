# frozen_string_literal: true

# Run *before* deploying the code that writes view_count .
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
