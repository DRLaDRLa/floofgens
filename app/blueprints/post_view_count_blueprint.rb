# frozen_string_literal: true

class PostViewCountBlueprint < Blueprinter::Base
  fields :post_id, :total_views, :index_dirty
  field :rank, if: ->(_field_name, _obj, options) { options[:ranked] }
end
