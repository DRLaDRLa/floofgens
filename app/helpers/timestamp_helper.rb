# frozen_string_literal: true

module TimestampHelper
  # Returns nil if the format doesn't match.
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

  def format_view_timestamp(value)
    return "" if value.nil?

    hours, value = value.divmod(3600)
    minutes, seconds = value.divmod(60)

    # I know this is dumb, but I can't find a better solution
    padding = seconds < 10 ? "0" : ""

    if hours > 0
      format("%<h>02d:%<m>02d:%<p>s%<s>.5g", { h: hours, m: minutes, p: padding, s: seconds })
    else
      format("%<m>02d:%<p>s%<s>.5g", { m: minutes, p: padding, s: seconds })
    end
  end

  # 0
  # 0.0
  # 0.5
  # .5
  # 120
  # 120.2
  # 120.250
  # 120s
  # 120.2s
  # 1200ms
  # 120.5ms
  # 1300us
  # 1300.5us
  # +120
  # +120.2
  # +1200ms
  # -120
  # -120.2
  # -1200ms
  # -1300us
  # 00:00
  # 04:03
  # 12:34.5
  # 12:34.500
  # +04:03
  # -04:03
  # -12:34.5
  # 00:00:00
  # 01:20:10
  # 07:02:05.100
  # 07:02:05.123456
  # 100:00:00
  # +01:20:10
  # -01:20:10
  # -07:02:05.100
end
