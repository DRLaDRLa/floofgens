# frozen_string_literal: true

module BulkUpdateRequestsHelper
  # Sortable columns of the bulk update request index, see IndexSortHelper.
  # Status sorts the pending requests first, newest first within each status, and has no reverse.
  BUR_INDEX_SORTS = {
    id: { "id_desc" => "descending", "id_asc" => "ascending" },
    status: { "status_desc" => "ascending" },
    updated_at: { "updated_at_desc" => "descending", "updated_at_asc" => "ascending" },
  }.freeze

  # The index defaults to the pending requests first, as does any order the model does not know.
  # No column sorts by the vote score.
  def bur_sort_link(column, label, classes)
    current = current_index_order(BUR_INDEX_SORTS, default: "status_desc", aliases: { "score_desc" => nil, "score_asc" => nil })
    index_sort_link(BUR_INDEX_SORTS, column, label, classes, current: current)
  end

  def approved?(command, antecedent, consequent)
    return false unless CurrentUser.is_admin?

    case command
    when :create_alias
      TagAlias.where(antecedent_name: antecedent, consequent_name: consequent, status: %w(active processing queued)).exists?

    when :create_implication
      TagImplication.where(antecedent_name: antecedent, consequent_name: consequent, status: %w(active processing queued)).exists?

    when :remove_alias
      TagAlias.where(antecedent_name: antecedent, consequent_name: consequent, status: "deleted").exists? || !TagAlias.where(antecedent_name: antecedent, consequent_name: consequent).exists?

    when :remove_implication
      TagImplication.where(antecedent_name: antecedent, consequent_name: consequent, status: "deleted").exists? || !TagImplication.where(antecedent_name: antecedent, consequent_name: consequent).exists?

    when :change_category
      tag, category = antecedent, consequent
      Tag.where(name: tag, category: Tag.categories.value_for(category)).exists?

    else
      false
    end
  end

  def failed?(command, antecedent, consequent)
    return false unless CurrentUser.is_admin?

    case command
    when :create_alias
      TagAlias.where(antecedent_name: antecedent, consequent_name: consequent).where("status like ?", "error: %").exists?

    when :create_implication
      TagImplication.where(antecedent_name: antecedent, consequent_name: consequent).where("status like ?", "error: %").exists?

    else
      false
    end
  end

  def collect_script_tags(tokenized)
    names = ::Set.new()
    tokenized.each do |cmd, arg1, arg2|
      case cmd
      when :create_alias, :create_implication, :remove_alias, :remove_implication
        names.add(arg1)
        names.add(arg2)
      when :change_category, :nuke_tag
        names.add(arg1)
      end
    end
    Tag.find_by_name_list(names)
  end

  def script_tag_links(cmd, arg1, arg2, script_tags)
    arg1_count = script_tags[arg1].try(:post_count).to_i
    arg2_count = script_tags[arg2].try(:post_count).to_i

    case cmd
    when :create_alias, :create_implication, :remove_alias, :remove_implication
      "[[#{arg1}]] (#{arg1_count}) -> [[#{arg2}]] (#{arg2_count})"

    when :mass_update
      "[[#{arg1}]] -> [[#{arg2}]]"

    when :nuke_tag
      "[[#{arg1}]] (#{arg1_count})"

    when :change_category
      "[[#{arg1}]] (#{arg1_count}) -> #{arg2}"
    end
  end

  def script_with_line_breaks(bur, with_decorations:)
    cache_key = "#{CurrentUser.is_admin? ? 'mod' : ''}#{with_decorations ? 'color' : ''}#{bur.cache_key_with_version}"
    Cache.fetch(cache_key, expires_in: 1.hour) do
      script_tokenized = BulkUpdateRequestImporter.tokenize(bur.script)
      script_tags = collect_script_tags(script_tokenized)
      script_tokenized.map do |cmd, arg1, arg2, arg3|
        if with_decorations && approved?(cmd, arg1, arg2)
          btag = "[color=green][s]"
          etag = "[/s][/color]"
        elsif with_decorations && failed?(cmd, arg1, arg2)
          btag = '[color=red][s]'
          etag = "[/s][/color]"
        end
        links = script_tag_links(cmd, arg1, arg2, script_tags)
        "#{btag}#{cmd.to_s.tr("_", " ")} #{links}#{arg3 if bur.is_pending?}#{etag}"
      end.join("\n")
    rescue BulkUpdateRequestImporter::Error
      "!!!!!!Invalid Script!!!!!!"
    end
  end
end
