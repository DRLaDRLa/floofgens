# frozen_string_literal: true

require "openapi_first"

# Checks every request that specs make to a documented endpoint against openapi/openapi.yaml.
module OpenapiValidation
  # Sent by the frontend or by specs, and deliberately left out of the documentation
  UNDOCUMENTED_PARAMS = %w[code ref show_filtered time_zone title_matches url[nested] v2].freeze
  # Only for staff, also left out
  STAFF_PARAMS = %w[deleted ip_addr is_deleted is_hidden locked_tags source staff_notes].freeze
  # Documented as security schemes instead of parameters
  AUTH_PARAMS = %w[login api_key].freeze

  # Unexpected errors, and routing errors, which specs can only cause on a documented path by stubbing
  IGNORED_STATUSES = [405, 500].freeze

  class UndocumentedParameterError < StandardError; end

  # The published document allows unlisted keys so that adding one doesn't break clients.
  # Specs forbid them instead, so that new keys can't go undocumented.
  def self.strict(node)
    case node
    when Hash
      node = node.transform_values { |value| strict(value) }
      STAFF_PARAMS.each { |filter| node["schema"]["properties"][filter] ||= {} } if node.values_at("name", "in") == %w[search query]
      node["additionalProperties"] = false if node["type"] == "object" && node.key?("properties")
      node
    when Array
      node.map { |value| strict(value) }
    else
      node
    end
  end

  DEFINITION = OpenapiFirst.parse(strict(YAML.load_file(OpenapiSchema::OUTPUT_PATH)))

  # OpenapiFirst::Test.observe does the same, but doesn't close the response when it raises.
  # That skips the end of Rails' request cycle, which then breaks the next example.
  def call(env)
    # A copy, since the parsed body is cached in it and Rails would then use that
    request = Rack::Request.new(env.dup)
    # Rails treats both the same for updates, so only PATCH is documented
    request = Rack::Request.new(request.env.merge("REQUEST_METHOD" => "PATCH")) if request.put? && DEFINITION.validate_request(request).unknown?
    validated = DEFINITION.validate_request(request)
    env["rack.input"]&.rewind
    raise validated.error.exception(validated) if validated.error&.type == :unsupported_media_type
    return super unless validated.known?

    # Keys that `strict` forbids fail against a schema of `false`
    undocumented_keys = (validated.error&.errors || []).select { |error| error.schema == false }.map(&:data_pointer).reject { |pointer| pointer.split("/").last.in?(STAFF_PARAMS) }
    undocumented = (validated.unknown_query_parameters || {}).keys - UNDOCUMENTED_PARAMS - AUTH_PARAMS + undocumented_keys

    status, headers, body = response = super
    # /artists/show_or_new.json also looks like /artists/{id}.json
    return response if validated.request_definition.path.include?("{") && ActionDispatch::Request.new(env).route_uri_pattern&.delete_suffix("(.:format)")&.exclude?(":")

    begin
      # Specs may send garbage on purpose, as long as it's refused
      raise UndocumentedParameterError, "#{request.request_method} #{request.path} has undocumented parameters: #{undocumented.join(', ')}" if undocumented.any? && [400, 403].exclude?(status)

      DEFINITION.validate_response(request, Rack::Response[status, headers, body], raise_error: true) unless status.in?(IGNORED_STATUSES)
    rescue StandardError
      body.close if body.respond_to?(:close)
      raise
    end
    response
  end
end

Rails.application.singleton_class.prepend(OpenapiValidation)
