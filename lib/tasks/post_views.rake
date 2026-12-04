# frozen_string_literal: true

namespace :post_views do
  desc "Regenerate the Ruby<->JS challenge parity fixtures (spec/fixtures/post_views/programs.json); commit the result"
  task dump_fixtures: :environment do
    fixtures = Array.new(200) do |i|
      program = PostViews::Program.build(key: "k" * 32, material: "fixture-#{i}")
      { js: program.to_js, answer: program.run.to_s }
    end
    path = Rails.root.join("spec/fixtures/post_views/programs.json")
    File.write(path, JSON.pretty_generate(fixtures))
    puts "wrote #{fixtures.size} programs to #{path}"
  end
end
