# frozen_string_literal: true

module PostViewHelper
  def post_view_tags(post)
    return "" if post.blank?

    categories = post.tag_categories
    changes = post.tag_array.map do |tag_name|
      tag.span(category_tag_post_link(tag_name, tag_name, categories))
    end

    tag.span(safe_join(changes, " "))
  end

  def format_post_view_count(count)
    number_to_human(count, precision: 2, significant: false, format: "%n%u", units: { thousand: "k", million: "M", billion: "G" })
  end

  private

  def category_tag_post_link(text, tag_name, categories)
    category = categories[tag_name] || 0
    link_to(text, posts_path(tags: tag_name), class: "tag-type-#{category}")
  end
end
