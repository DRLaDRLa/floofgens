# frozen_string_literal: true

require "rails_helper"

RSpec.describe OpenapiSchema do
  it "matches the committed openapi.yaml" do
    expect(described_class::OUTPUT_PATH.read).to eq(described_class.render),
                                                 "openapi/openapi.yaml is outdated. Run `docker compose run --rm rails_dev openapi:generate` and commit the result."
  end

  describe ".for_blueprint" do
    def schema_for(&)
      described_class.for_blueprint(Class.new(Blueprinter::Base, &), :default, Post)
    end

    it "reads types and nullability from the database" do
      expect(schema_for { fields :score, :parent_id }[:properties]).to eq(
        score: { type: "integer" },
        parent_id: { type: %w[integer null] },
      )
    end

    it "does not require conditional fields" do
      schema = schema_for do
        field :id
        field :score, if: ->(*) { false }
      end
      expect(schema[:required]).to eq([:id])
      expect(schema[:properties].keys).to eq(%i[id score])
    end

    it "adds the schema option to the column type" do
      expect(schema_for { field :rating, schema: { enum: %w[s] } }[:properties]).to eq(rating: { type: "string", enum: %w[s] })
    end

    it "refuses to guess the type of methods, blocks, decimals and arrays" do
      expect { schema_for { field :uploader_name } }.to raise_error(described_class::MissingSchemaError, /uploader_name/)
      expect { schema_for { field(:score) { "a string" } } }.to raise_error(described_class::MissingSchemaError)
      expect { schema_for { field :duration } }.to raise_error(described_class::MissingSchemaError)
      expect { schema_for { field :pool_ids } }.to raise_error(described_class::MissingSchemaError)
    end
  end
end
