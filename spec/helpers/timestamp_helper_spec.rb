# frozen_string_literal: true

require "rails_helper"

RSpec.describe TimestampHelper do
  describe "#parse_video_timestamp" do
    {
      "0" => 0,
      "120.25" => 120.25,
      "04:03" => 243,
      "1:20:10" => 4810,
      "100:00:00" => 360_000,
      "90:90" => 5490,
      " 5 " => 5,
      5 => 5,
    }.each do |input, seconds|
      it "parses #{input.inspect}" do
        expect(helper.parse_video_timestamp(input)).to eq(seconds)
      end
    end

    [nil, "", "  ", "abc", "-1", "+1", ".5", "5.", "120s", "1::2", "1.5:00", "1:2:3:4"].each do |input|
      it "returns nil for #{input.inspect}" do
        expect(helper.parse_video_timestamp(input)).to be_nil
      end
    end
  end

  describe "#format_view_timestamp" do
    {
      nil => "",
      0 => "00:00",
      5.5 => "00:05.5",
      65 => "01:05",
      754.5 => "12:34.5",
      3600 => "01:00:00",
      4810.25 => "01:20:10.25",
      # millisecond precision
      1.23456 => "00:01.235",
      12.3456 => "00:12.346",
      59.9996 => "01:00",
      3599.9996 => "01:00:00",
    }.each do |value, formatted|
      it "formats #{value.inspect} as #{formatted.inspect}" do
        expect(helper.format_view_timestamp(value)).to eq(formatted)
      end
    end
  end
end
