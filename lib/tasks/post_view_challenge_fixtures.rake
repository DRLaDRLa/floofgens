# frozen_string_literal: true

namespace :post_view do
  desc "Regenerate the Ruby<->JS challenge parity fixtures"
  task dump_fixtures: :environment do
    fixtures = Array.new(200) do |i|
      program = PostView::Program.build(key: "k" * 32, material: "fixture-#{i}")
      { js: program.to_js, answer: program.run.to_s }
    end
    path = Rails.root.join("spec/fixtures/post_view/programs.json")
    File.write(path, JSON.pretty_generate(fixtures))
    puts "wrote #{fixtures.size} programs to #{path}"
  end
end
