# frozen_string_literal: true

# Postgres' to_tsvector takes quadratic time on long runs of these characters (it looks
# ahead for emails, hosts and file paths), so indexed text columns can hit statement_timeout.
class UnbrokenTextValidator < ActiveModel::EachValidator
  MAX_LENGTH = 1_000
  RUN = %r{[a-zA-Z0-9_@.~/-]+}

  def validate_each(record, attribute, value)
    # Existing rows may already contain such runs, and must stay editable.
    return unless record.will_save_change_to_attribute?(attribute)
    # Purely alphanumeric runs are parsed in linear time.
    return unless value.to_s.scan(RUN).any? { |run| run.length > MAX_LENGTH && run.match?(/[^a-zA-Z0-9]/) }

    record.errors.add(attribute, "contains a section longer than #{MAX_LENGTH} characters without any spaces")
  end
end
