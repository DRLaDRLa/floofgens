# frozen_string_literal: true

require "rails_helper"

# Every action that can answer with JSON has to be in openapi/source.yaml or in openapi/undocumented.yaml.
# Actions are compared instead of paths, since several paths can lead to the same action.
RSpec.describe "OpenAPI route coverage" do # rubocop:disable RSpec/DescribeClass
  let(:undocumented) do
    YAML.load_file(Rails.root.join("openapi/undocumented.yaml")).values.flat_map do |controllers|
      controllers.flat_map { |controller, actions| actions.map { |action| "#{controller}##{action}" } }
    end
  end

  let(:documented) do
    YAML.load_file(OpenapiSchema::OUTPUT_PATH)["paths"].flat_map do |path, operations|
      operations.slice("get", "post", "put", "patch", "delete").keys.map do |verb|
        route = Rails.application.routes.recognize_path(path.gsub(/{\w+}/, "1"), method: verb)
        "#{route[:controller]}##{route[:action]}"
      end
    end
  end

  let(:json_actions) do
    routes = Rails.application.routes.routes.map { |route| route.defaults.values_at(:controller, :action) }
    routes.uniq.select { |controller, action| controller && json?(controller, action) }.map { |route| route.join("#") }
  end

  # Errs on the side of too many: a `respond_to :json` counts even if the action then only renders HTML.
  def json?(controller, action)
    return false if action.in?(%w[new edit]) # HTML forms

    controller = "#{controller}_controller".camelize.constantize
    return false unless controller.action_methods.include?(action)

    declares_json?(controller, action) || renders_json?(controller, action)
  end

  # Looks for "json" in the action, and in the controller's own private methods that it calls.
  def renders_json?(controller, action)
    code = bytecode(controller, action)
    helpers = controller.private_instance_methods(false).select { |name| code.include?("mid:#{name},") }
    [code, *helpers.map { |name| bytecode(controller, name) }].any?(/json/i)
  end

  def bytecode(controller, method)
    RubyVM::InstructionSequence.of(controller.instance_method(method)).disasm
  end

  def declares_json?(controller, action)
    options = controller.try(:mimes_for_respond_to)&.dig(:json)
    return false if options.nil?

    only, except = options.values_at(:only, :except).map { |actions| Array(actions).map(&:to_s) }
    (only.empty? || only.include?(action)) && except.exclude?(action)
  end

  it "has no JSON actions that are missing from the documentation" do
    expect(json_actions - documented - undocumented).to be_empty,
                                                        -> { "Document these in openapi/source.yaml, or list them in openapi/undocumented.yaml: #{(json_actions - documented - undocumented).join(', ')}" }
  end

  it "lists only existing, undocumented actions in undocumented.yaml, once each" do
    outdated = undocumented - (json_actions - documented)
    expect(outdated).to be_empty, "Remove these from openapi/undocumented.yaml: #{outdated.join(', ')}"
    expect(undocumented.tally.select { |_, count| count > 1 }).to be_empty
  end

  it "documents only paths that exist" do
    expect(documented).not_to include("static#not_found")
  end
end
