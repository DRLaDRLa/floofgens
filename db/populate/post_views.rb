# frozen_string_literal: true

module Populate
  # Seeds post view counts: a per-day row for each of `days` and the all-time total, for random existing posts.
  # Views follow a long tail, with a few popular posts and many barely viewed ones. Days below the minimum
  # the app keeps get no row, as in production, but still count towards the total.
  class PostViews < Base
    MAX_DAILY = 500      # views per day of the most popular post, before the day-to-day jitter
    MAX_HISTORY = 20_000 # views before the period, on top of the daily views created here
    MAX_DAYS = 30

    def call
      populate(days: options.fetch(:days, 0), posts_count: options.fetch(:posts_count, 0))
    end

    private

    def populate(days:, posts_count:)
      return unless days > 0 && posts_count > 0

      post_ids = options.fetch(:posts, []).map(&:id)
      post_ids = random_posts(limit: posts_count).pluck(:id) if post_ids.empty?
      if post_ids.empty?
        log "* No posts to create view counts for, populate some first"
        return
      end

      days = days.clamp(1, MAX_DAYS)
      log "* Creating post view counts for past #{days} days (#{post_ids.size} posts)"

      today = PostView.today
      minimum = PostView.daily_view_minimum_count
      reindex = options.fetch(:reindex, true)
      below_minimum = 0

      post_ids.each do |post_id|
        popularity = rand**3 # most posts end up near zero, a few near one
        per_day = ((today - (days - 1))..today).index_with do |_day|
          (popularity * MAX_DAILY * rand(0.5..1.5)).round + 1
        end

        per_day.each do |day, count|
          if count < minimum
            below_minimum += 1
            PostDailyView.where(post_id: post_id, viewed_on: day).delete_all # a row left by an earlier run
            next
          end

          view = PostDailyView.find_or_initialize_by(post_id: post_id, viewed_on: day)
          view.view_count = count
          view.save!
        end

        count = PostViewCount.find_or_initialize_by(post_id: post_id)
        count.total_views = (popularity * MAX_HISTORY).round + per_day.values.sum
        count.daily_views = per_day.fetch(today)
        count.daily_on = today
        count.index_dirty = !reindex
        count.save!
      end

      log "  Created view counts for #{post_ids.size} posts across #{days} days:"
      log "    #{PostDailyView.count} daily records (#{below_minimum} days below the minimum of #{minimum} not stored)"
      log "    #{PostViewCount.count} all time records"

      Reindex.call(post_ids, versions: false) if reindex
    end
  end
end
