# frozen_string_literal: true

module TakedownsHelper
  def pretty_takedown_status(takedown)
    status = takedown.status.capitalize
    classes = {
      "inactive" => "background-grey",
      "denied" => "background-red",
      "partial" => "background-green",
      "approved" => "background-green",
    }
    tag.td(status, class: classes[takedown.status])
  end

  def takedown_source_link(source)
    return tag.span("(none)", class: "text-muted") if source.blank?

    url = source.match?(%r{\Ahttps?://}i) ? source : "https://#{source}"
    link_to(source, url, rel: "noopener noreferrer nofollow")
  end
end
