# frozen_string_literal: true

module PostViews
  module RequestFilter
    # Googlebot & co. execute JavaScript, so UA filtering still matters even with the challenge.
    # "HeadlessChrome" only catches lazy automation; it is not a security control.
    KNOWN_BOTS = /
      Googlebot|AdsBot-Google|GoogleOther|Storebot-Google|Bingbot|msnbot|DuckDuckBot|Applebot|
      Baiduspider|YandexBot|Twitterbot|facebookexternalhit|facebot|ia_archiver|Slackbot|Discordbot|
      TelegramBot|UptimeRobot|Pingdom|HeadlessChrome
    /xi

    PREFETCH_HEADERS = %w[Purpose Sec-Purpose X-Purpose X-Moz].freeze

    module_function

    def countable?(request) = !prefetch?(request) && !bot?(request)

    def prefetch?(request)
      PREFETCH_HEADERS.any? do |header|
        value = request.headers[header].to_s.downcase
        value.include?("prefetch") || value.include?("prerender")
      end
    end

    def bot?(request)
      ua = request.user_agent.to_s
      ua.present? && ua.match?(KNOWN_BOTS)
    end
  end
end
