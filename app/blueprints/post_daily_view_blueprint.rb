# frozen_string_literal: true

class PostDailyViewBlueprint < Blueprinter::Base
  fields :post_id, :viewed_on, :view_count
  field :rank, if: ->(_field_name, _obj, options) { options[:ranked] }
end
