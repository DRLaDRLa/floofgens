# frozen_string_literal: true

require "rails_helper"

# ---------------------------------------------------------------------------
# Targets. Keep these in sync with UserIpAddressPruneJob#perform; the
# "covers every inet column" example below fails if a column is missed.
#
# [model, factory, ip column, timestamp column the job keys on]
# ---------------------------------------------------------------------------

# Scrubbed to SCRUBBED_IP
SCRUB_MODELS = [
  [CommentVote, :comment_vote, :user_ip_addr, :updated_at],
  [Comment, :comment, :updater_ip_addr, :updated_at],
  [DestroyedPost, :destroyed_post_with_uploader, :uploader_ip_addr, :created_at],
  [ForumPost, :forum_post, :creator_ip_addr, :created_at],
  [PostReportReason, :post_report_reason, :creator_ip_addr, :created_at],
  [PostSet, :post_set, :creator_ip_addr, :created_at],
  [PostVote, :post_vote, :user_ip_addr, :updated_at],
  [UserDataImport, :user_data_import, :creator_ip_addr, :updated_at],
  [UserFeedback, :user_feedback, :creator_ip_addr, :created_at],
  [User, :user, :last_ip_addr, :last_logged_in_at],
  [Appeal, :appeal, :creator_ip_addr, :created_at],
  [ArtistVersion, :artist_version, :updater_ip_addr, :updated_at],
  [AvoidPostingVersion, :avoid_posting_version, :updater_ip_addr, :updated_at],
  [AvoidPosting, :avoid_posting, :creator_ip_addr, :created_at],
  [AvoidPosting, :avoid_posting, :updater_ip_addr, :updated_at],
  [Blip, :blip, :creator_ip_addr, :created_at],
  [BulkUpdateRequest, :bulk_update_request, :user_ip_addr, :created_at],
  [Comment, :comment, :creator_ip_addr, :created_at],
  [DestroyedPost, :destroyed_post, :destroyer_ip_addr, :created_at],
  [Dmail, :dmail, :creator_ip_addr, :created_at],
  [EditHistory, :edit_history, :ip_addr, :created_at],
  [ExceptionLog, :exception_log, :ip_addr, :created_at],
  [ForumTopic, :forum_topic, :creator_ip_addr, :created_at],
  [NoteVersion, :note_version, :updater_ip_addr, :updated_at],
  [Note, :note, :creator_ip_addr, :created_at],
  [PoolVersion, :pool_version, :updater_ip_addr, :updated_at],
  [PostFlag, :post_flag, :creator_ip_addr, :created_at],
  [PostDeletion, :post_deletion, :creator_ip_addr, :created_at],
  [PostReplacement, :post_replacement, :creator_ip_addr, :created_at],
  [PostVersion, :post_version, :updater_ip_addr, :updated_at],
  [Post, :post, :uploader_ip_addr, :created_at],
  [StaffWikiVersion, :staff_wiki_version, :updater_ip_addr, :updated_at],
  [TagAlias, :tag_alias, :creator_ip_addr, :created_at],
  [TagImplication, :tag_implication, :creator_ip_addr, :created_at],
  [Takedown, :takedown, :creator_ip_addr, :created_at],
  [Ticket, :ticket, :creator_ip_addr, :created_at],
  [Upload, :upload, :uploader_ip_addr, :created_at],
  [WikiPageVersion, :wiki_page_version, :updater_ip_addr, :updated_at],
].freeze

# Nullable, cleared to NULL (not scrubbed)
CLEAR_MODELS = [
  [ApiKey, :api_key, :last_ip_address, :last_used_at],
].freeze

# Models whose IPs the job must never touch.
#   UserIpAddress: rows are deleted by the prune, never rewritten.
#   IpBan:         the IP *is* the ban; scrubbing it would alter the ban.
#   UserSession:   has its own 30 day retention.
#   AsnRange:      not applicable
UNTOUCHED_MODELS = { IpBan => :ip_ban, UserSession => :user_session, AsnRange => :asn_range }.freeze

RSpec.describe UserIpAddressPruneJob do
  include_context "as admin"

  let(:user) { create(:user) }
  let(:retention) { 1.year }
  # Just outside / just inside the retention window, so every example also
  # exercises the cutoff boundary rather than only far-apart timestamps.
  let(:stale_time) { (retention + 1.hour).ago }
  let(:fresh_time) { (retention - 1.hour).ago }
  let(:scrubbed_ip) { IPAddr.new(described_class::SCRUBBED_IP) }

  before { stub_retention_period(retention) }

  def stub_retention_period(period)
    allow(Danbooru.config.custom_configuration).to receive(:user_ip_retention_period).and_return(period)
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  def create_row(model, factory)
    create(factory).public_send(model.primary_key)
  end

  def create_with(model, factory, ip_col, ip, timestamps)
    id = create_row(model, factory)
    model.unscoped.where(model.primary_key => id).update_all({ ip_col => ip }.merge(timestamps))
    id
  end

  def column_value(model, id, column)
    model.unscoped.where(model.primary_key => id).pick(column)
  end

  def inet_columns(model)
    model.columns.select { |c| c.type == :inet }.map { |c| [model.table_name, c.name] }
  end

  # The job's own timestamp column, plus created_at/updated_at (whichever exist)
  # which get `other_time`.
  def timestamps_for(model, timestamp_col, time, other_time: time)
    result = { timestamp_col.to_s => time }
    %w[created_at updated_at].each do |name|
      next if name == timestamp_col.to_s || model.column_names.exclude?(name)

      result[name] = other_time
    end
    result
  end

  # ---------------------------------------------------------------------------
  # user_ip_addresses: deleted, not scrubbed
  # ---------------------------------------------------------------------------

  describe "user_ip_addresses" do
    it "deletes rows unseen past the retention period and keeps recent ones" do
      stale = create(:user_ip_address, user: user, ip_addr: "203.0.113.1",
                                       last_seen_at: stale_time, first_seen_at: stale_time)
      fresh = create(:user_ip_address, user: user, ip_addr: "203.0.113.2",
                                       last_seen_at: fresh_time, first_seen_at: fresh_time)

      expect { described_class.new.perform }.to change(UserIpAddress, :count).by(-1)
      expect(UserIpAddress.exists?(fresh.id)).to be(true)
      expect(UserIpAddress.exists?(stale.id)).to be(false)
    end

    it "keys on last_seen_at, not first_seen_at" do
      long_lived = create(:user_ip_address, user: user, ip_addr: "203.0.113.3",
                                            first_seen_at: stale_time, last_seen_at: fresh_time)
      abandoned = create(:user_ip_address, user: user, ip_addr: "203.0.113.4",
                                           first_seen_at: fresh_time, last_seen_at: stale_time)

      described_class.new.perform

      expect(UserIpAddress.exists?(long_lived.id)).to be(true)
      expect(UserIpAddress.exists?(abandoned.id)).to be(false)
    end

    it "deletes stale rows across multiple users" do
      other_user = create(:user)
      stale_ids = [user, other_user].each_with_index.map do |u, i|
        create(:user_ip_address, user: u, ip_addr: "203.0.113.#{10 + i}",
                                 last_seen_at: stale_time, first_seen_at: stale_time).id
      end

      described_class.new.perform

      expect(UserIpAddress.where(id: stale_ids)).to be_empty
    end

    it "does not rewrite the ip of surviving rows" do
      fresh = create(:user_ip_address, user: user, ip_addr: "203.0.113.30",
                                       last_seen_at: fresh_time, first_seen_at: fresh_time)

      described_class.new.perform

      expect(fresh.reload.ip_addr).to eq(IPAddr.new("203.0.113.30"))
    end

    it "honors a configured retention period" do
      stub_retention_period(30.days)
      old = create(:user_ip_address, user: user, ip_addr: "203.0.113.31",
                                     last_seen_at: 60.days.ago, first_seen_at: 60.days.ago)
      recent = create(:user_ip_address, user: user, ip_addr: "203.0.113.32",
                                        last_seen_at: 10.days.ago, first_seen_at: 10.days.ago)

      described_class.new.perform

      expect(UserIpAddress.exists?(old.id)).to be(false)
      expect(UserIpAddress.exists?(recent.id)).to be(true)
    end
  end

  # ---------------------------------------------------------------------------
  # Scrubbed columns: every scrub_ip call in the job
  # ---------------------------------------------------------------------------

  SCRUB_MODELS.each do |model, factory, ip_col, ts_col|
    describe "#{model.name}##{ip_col} (keyed on #{ts_col})" do
      it "scrubs stale values to SCRUBBED_IP and preserves fresh ones" do
        other = %w[created_at updated_at].find { |n| n != ts_col.to_s && model.column_names.include?(n) }

        stale = create_with(model, factory, ip_col, "203.0.113.1", timestamps_for(model, ts_col, stale_time))
        fresh = create_with(model, factory, ip_col, "203.0.113.2", timestamps_for(model, ts_col, fresh_time))
        # Only the job's own timestamp column decides; the model's other one must not.
        fresh_by_ts = create_with(model, factory, ip_col, "203.0.113.3",
                                  timestamps_for(model, ts_col, fresh_time, other_time: stale_time))
        stale_by_ts = create_with(model, factory, ip_col, "203.0.113.4",
                                  timestamps_for(model, ts_col, stale_time, other_time: fresh_time))

        described_class.new.perform

        aggregate_failures do
          expect(column_value(model, stale, ip_col)).to eq(scrubbed_ip)
          expect(column_value(model, fresh, ip_col)).to eq(IPAddr.new("203.0.113.2"))
          if other
            expect(column_value(model, fresh_by_ts, ip_col)).to eq(IPAddr.new("203.0.113.3"))
            expect(column_value(model, stale_by_ts, ip_col)).to eq(scrubbed_ip)
          end
        end
      end

      it "does not bump updated_at and is idempotent" do
        skip "#{model.name} has no updated_at" unless model.column_names.include?("updated_at")

        id = create_with(model, factory, ip_col, "203.0.113.5", timestamps_for(model, ts_col, stale_time))

        described_class.new.perform
        described_class.new.perform

        aggregate_failures do
          expect(column_value(model, id, ip_col)).to eq(scrubbed_ip)
          expect(column_value(model, id, :updated_at)).to be_within(1.second).of(stale_time)
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Cleared (NULL) columns
  # ---------------------------------------------------------------------------

  CLEAR_MODELS.each do |model, factory, ip_col, ts_col|
    describe "#{model.name}##{ip_col} (keyed on #{ts_col})" do
      it "clears stale values to NULL (not SCRUBBED_IP) and preserves fresh ones" do
        stale = create_with(model, factory, ip_col, "203.0.113.1", timestamps_for(model, ts_col, stale_time))
        fresh = create_with(model, factory, ip_col, "203.0.113.2", timestamps_for(model, ts_col, fresh_time))

        described_class.new.perform

        expect(column_value(model, stale, ip_col)).to be_nil
        expect(column_value(model, fresh, ip_col)).to eq(IPAddr.new("203.0.113.2"))
      end

      it "leaves rows that already have no ip alone" do
        id = create_with(model, factory, ip_col, nil, timestamps_for(model, ts_col, stale_time))

        expect { described_class.new.perform }.not_to raise_error

        expect(column_value(model, id, ip_col)).to be_nil
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Tables the job must leave alone
  # ---------------------------------------------------------------------------

  UNTOUCHED_MODELS.each do |model, factory|
    it "does not modify #{model.name} ips" do
      ip_cols = inet_columns(model).map(&:last)
      id = create_row(model, factory)
      stale_timestamps = (%w[created_at updated_at last_seen_at] & model.column_names).index_with { stale_time }
      model.unscoped.where(model.primary_key => id).update_all(stale_timestamps) if stale_timestamps.any?
      before = ip_cols.index_with { |col| column_value(model, id, col) }

      described_class.new.perform

      ip_cols.each do |col|
        expect(column_value(model, id, col)).to eq(before[col]), "#{model.name}##{col} was modified"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Guard: a newly added inet column must be handled (or explicitly exempted)
  # ---------------------------------------------------------------------------

  it "covers every inet column in the schema" do
    Rails.application.eager_load!

    handled = (SCRUB_MODELS + CLEAR_MODELS).map { |model, _factory, col, _ts| [model.table_name, col.to_s] }
    exempt = (UNTOUCHED_MODELS.keys + [UserIpAddress]).flat_map { |model| inet_columns(model) }

    all_inet = ApplicationRecord.descendants
                                .reject(&:abstract_class?)
                                .map(&:base_class).uniq
                                .select(&:table_exists?)
                                .flat_map { |model| inet_columns(model) }
                                .uniq

    missing = all_inet - handled - exempt
    expect(missing).to be_empty, "inet columns not handled by UserIpAddressPruneJob or exempted in this spec: " \
                                 "#{missing.map { |t, c| "#{t}.#{c}" }.join(', ')}"
  end

  # ---------------------------------------------------------------------------
  # Cross-cutting behavior
  # ---------------------------------------------------------------------------

  describe "configured retention period" do
    it "applies to scrubbed columns" do
      stub_retention_period(30.days)
      old_id = create_with(Blip, :blip, :creator_ip_addr, "203.0.113.60",
                           { "created_at" => 60.days.ago, "updated_at" => 60.days.ago })
      recent_id = create_with(Blip, :blip, :creator_ip_addr, "203.0.113.61",
                              { "created_at" => 10.days.ago, "updated_at" => 10.days.ago })

      described_class.new.perform

      expect(column_value(Blip, old_id, :creator_ip_addr)).to eq(scrubbed_ip)
      expect(column_value(Blip, recent_id, :creator_ip_addr)).to eq(IPAddr.new("203.0.113.61"))
    end

    it "applies to cleared columns" do
      stub_retention_period(30.days)
      old_id = create_with(ApiKey, :api_key, :last_ip_address, "203.0.113.62", { "last_used_at" => 60.days.ago })
      recent_id = create_with(ApiKey, :api_key, :last_ip_address, "203.0.113.63", { "last_used_at" => 10.days.ago })

      described_class.new.perform

      expect(column_value(ApiKey, old_id, :last_ip_address)).to be_nil
      expect(column_value(ApiKey, recent_id, :last_ip_address)).to eq(IPAddr.new("203.0.113.63"))
    end
  end

  describe "SCRUBBED_IP" do
    it "is a valid IP address" do
      expect { IPAddr.new(described_class::SCRUBBED_IP) }.not_to raise_error
    end

    it "is in a documentation-reserved range (RFC 5737 TEST-NET-1)" do
      expect(IPAddr.new("192.0.2.0/24")).to include(IPAddr.new(described_class::SCRUBBED_IP))
    end
  end

  # ---------------------------------------------------------------------------
  # End-to-end with records created the normal way (stale/fresh set at creation)
  # ---------------------------------------------------------------------------

  describe "with factory-built records" do
    it "scrubs previously-nullable columns instead of nulling them" do
      stale_comment = create(:comment, creator_id: user.id, creator_ip_addr: "203.0.113.10", created_at: stale_time)
      stale_comment.update_columns(updater_ip_addr: "203.0.113.11", updated_at: stale_time)
      fresh_comment = create(:comment, creator_id: user.id, creator_ip_addr: "203.0.113.12", created_at: fresh_time)
      fresh_comment.update_columns(updater_ip_addr: "203.0.113.13", updated_at: fresh_time)

      stale_post_vote = create(:post_vote, user: user, user_ip_addr: "203.0.113.14",
                                           created_at: stale_time, updated_at: stale_time)
      fresh_post_vote = create(:post_vote, user: user, user_ip_addr: "203.0.113.15",
                                           created_at: fresh_time, updated_at: fresh_time)

      stale_user = create(:user, last_ip_addr: "203.0.113.16", last_logged_in_at: stale_time)
      fresh_user = create(:user, last_ip_addr: "203.0.113.17", last_logged_in_at: fresh_time)

      described_class.new.perform

      expect(stale_comment.reload.updater_ip_addr).to eq(scrubbed_ip)
      expect(fresh_comment.reload.updater_ip_addr).to eq(IPAddr.new("203.0.113.13"))

      expect(stale_post_vote.reload.user_ip_addr).to eq(scrubbed_ip)
      expect(fresh_post_vote.reload.user_ip_addr).to eq(IPAddr.new("203.0.113.15"))

      expect(stale_user.reload.last_ip_addr).to eq(scrubbed_ip)
      expect(fresh_user.reload.last_ip_addr).to eq(IPAddr.new("203.0.113.17"))
    end

    it "scrubs non-nullable columns and preserves recent records" do
      stale_comment = create(:comment, creator_id: user.id, creator_ip_addr: "203.0.113.20", created_at: stale_time)
      stale_comment.update_columns(updated_at: stale_time)
      fresh_comment = create(:comment, creator_id: user.id, creator_ip_addr: "203.0.113.21", created_at: fresh_time)
      fresh_comment.update_columns(updated_at: fresh_time)

      stale_post = create(:post, uploader: user, uploader_ip_addr: "203.0.113.22", created_at: stale_time)
      fresh_post = create(:post, uploader: user, uploader_ip_addr: "203.0.113.23", created_at: fresh_time)

      stale_dmail = create(:dmail, owner: user, from: user, to: user, creator_ip_addr: "203.0.113.24",
                                   created_at: stale_time, updated_at: stale_time)
      fresh_dmail = create(:dmail, owner: user, from: user, to: user, creator_ip_addr: "203.0.113.25",
                                   created_at: fresh_time, updated_at: fresh_time)

      described_class.new.perform

      expect(stale_comment.reload.creator_ip_addr).to eq(scrubbed_ip)
      expect(fresh_comment.reload.creator_ip_addr).to eq(IPAddr.new("203.0.113.21"))

      expect(stale_post.reload.uploader_ip_addr).to eq(scrubbed_ip)
      expect(fresh_post.reload.uploader_ip_addr).to eq(IPAddr.new("203.0.113.23"))

      expect(stale_dmail.reload.creator_ip_addr).to eq(scrubbed_ip)
      expect(fresh_dmail.reload.creator_ip_addr).to eq(IPAddr.new("203.0.113.25"))
    end

    it "does not scrub ip_bans" do
      ip_ban = create(:ip_ban, creator: user, ip_addr: "203.0.113.50",
                               created_at: stale_time, updated_at: stale_time)

      described_class.new.perform

      expect(ip_ban.reload.ip_addr).to eq(IPAddr.new("203.0.113.50"))
    end

    it "does not fire unexpected update triggers when scrubbing stale IPs" do
      stale_post = create(:post, uploader: user, uploader_ip_addr: "203.0.113.30", created_at: stale_time)
      fresh_post = create(:post, uploader: user, uploader_ip_addr: "203.0.113.31", created_at: fresh_time)
      original_change_seq = stale_post.change_seq

      described_class.new.perform

      stale_post.reload
      fresh_post.reload

      expect(stale_post.uploader_ip_addr).to eq(scrubbed_ip)
      expect(stale_post.change_seq).to eq(original_change_seq)
      expect(fresh_post.uploader_ip_addr).to eq(IPAddr.new("203.0.113.31"))
    end
  end
end
