# frozen_string_literal: true

module TimestampHelper
  # Returns nil if the format doesn't match.
  # Should match parseVideoTimestamp in app/javascript/src/js/pages/posts/show/ThumbSettingsDialog.ts
  def parse_video_timestamp(str)
    str = str.to_s.strip
    return nil if str.blank?

    # 3 colon separated numbers, for hours, minutes and seconds in that order.
    # seconds can have decimals. Unlike true sexagesimal, this allows values >= 60.
    # The math still checks out, so there's no reason to care about that really.
    if (match = str.match(/\A(?:(?:(\d+):)?(\d+):)?(\d+(?:\.\d+)?)\z/))
      hours = match[1] ? Integer(match[1]) : 0
      minutes = match[2] ? Integer(match[2]) : 0
      seconds = Float(match[3])
      (hours * 3600) + (minutes * 60) + seconds
    end
  rescue ArgumentError
    nil
  end

  # Millisecond precision.
  # Should match formatTimestamp in app/javascript/src/js/pages/posts/show/ThumbSettingsDialog.ts
  def format_view_timestamp(value)
    return "" if value.nil?

    # Rounded before splitting, so that 59.9996 carries over into the minutes
    hours, rest = (value.to_f * 1000).round.divmod(3_600_000)
    minutes, rest = rest.divmod(60_000)
    seconds, milliseconds = rest.divmod(1000)

    result = format("%<m>02d:%<s>02d", m: minutes, s: seconds)
    result += format(".%03d", milliseconds).sub(/0+\z/, "") if milliseconds > 0
    result = format("%<h>02d:%<rest>s", h: hours, rest: result) if hours > 0
    result
  end
end
