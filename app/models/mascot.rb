# frozen_string_literal: true

class Mascot < ApplicationRecord
  belongs_to_creator

  array_attribute :available_on, parse: /[^,]+/, join_character: ","
  attr_accessor :mascot_file, :front_file, :remove_front_image

  MAX_FILE_SIZES = { "jpg" => 500.kilobytes, "png" => 500.kilobytes }.freeze
  MAX_DIMENSION = 1_500

  validates :display_name, :background_color, :foreground_color, :artist_url, :artist_name, presence: true
  validates :artist_url, format: { with: %r{\Ahttps?://}, message: "must start with http:// or https://" }
  validates :mascot_file, presence: true, on: :create
  validate :set_file_properties
  validate :set_front_file_properties
  validates :md5, uniqueness: true
  validate if: :mascot_file do |mascot|
    FileValidator.new(mascot, mascot_file.path).validate(max_file_sizes: MAX_FILE_SIZES, max_width: MAX_DIMENSION, max_height: MAX_DIMENSION)
  end
  validate :validate_front_file, if: -> { front_file.present? }
  validate :validate_matching_canvas, if: -> { front_md5.present? && (mascot_file.present? || front_file.present?) }
  validate :validate_files_not_shared, if: -> { md5_changed? || front_md5_changed? }

  after_commit :invalidate_cache
  after_save_commit :write_storage_files
  after_destroy_commit :remove_storage_files

  def set_file_properties
    return if mascot_file.blank?

    self.file_ext = file_header_to_file_ext(mascot_file.path)
    self.md5 = Digest::MD5.file(mascot_file.path).hexdigest
  end

  def set_front_file_properties
    if front_file.present?
      self.front_file_ext = file_header_to_file_ext(front_file.path)
      self.front_md5 = Digest::MD5.file(front_file.path).hexdigest
    elsif remove_front_image.to_s.truthy?
      self.front_file_ext = nil
      self.front_md5 = nil
    end
  end

  def write_storage_files
    storage = Danbooru.config.storage_manager
    previous = [[md5_previously_was, file_ext_previously_was], [front_md5_previously_was, front_file_ext_previously_was]]
    # Delete before storing: the front and back images may have swapped places.
    (previous - stored_files).each { |md5, ext| storage.delete_mascot(md5, ext) if md5.present? }

    storage.store_mascot(mascot_file, md5, file_ext) if mascot_file.present?
    storage.store_mascot(front_file, front_md5, front_file_ext) if front_file.present?
  end

  def self.active_for_browser
    active_for_browser_internal[:by_id]
  end

  # Per site: the list depends on app_name and the storage URL (doc 38)
  def self.active_cache_key(site = CurrentSite.cache_key)
    ["active_mascots", site].compact.join(":")
  end

  def self.active_for_browser_base64
    active_for_browser_internal[:base64]
  end

  private_class_method def self.active_for_browser_internal
    Cache.fetch(active_cache_key, expires_in: 1.day) do
      query = Mascot.where(active: true).where("? = ANY(available_on)", Danbooru.config.app_name)
      mascots = query.map do |mascot|
        mascot.slice(:id, :background_color, :foreground_color, :is_layered, :artist_url, :artist_name).merge(background_url: mascot.url_path, front_url: mascot.front_url_path)
      end
      mascots = mascots.index_by { |mascot| mascot["id"] }
      { by_id: mascots, base64: Base64.strict_encode64(mascots.to_json) }
    end
  end

  def invalidate_cache
    CurrentSite.cache_keys.each { |site| Cache.delete(Mascot.active_cache_key(site)) }
  end

  def remove_storage_files
    stored_files.each { |md5, ext| Danbooru.config.storage_manager.delete_mascot(md5, ext) }
  end

  # [md5, file_ext] of every image this mascot has in storage
  def stored_files
    [[md5, file_ext], [front_md5, front_file_ext]].select { |md5, _ext| md5.present? }
  end

  def url_path
    Danbooru.config.storage_manager.mascot_url(md5, file_ext)
  end

  def front_url_path
    Danbooru.config.storage_manager.mascot_url(front_md5, front_file_ext) if front_md5.present?
  end

  def file_path
    Danbooru.config.storage_manager.mascot_path(md5, file_ext)
  end

  def front_file_path
    Danbooru.config.storage_manager.mascot_path(front_md5, front_file_ext) if front_md5.present?
  end

  concerning :ValidationMethods do
    def dimensions
      @dimensions ||= calculate_dimensions(mascot_file.path)
    end

    def image_width
      dimensions[0]
    end

    def image_height
      dimensions[1]
    end

    def file_size
      @file_size ||= Danbooru.config.storage_manager.open(mascot_file.path).size
    end

    def validate_front_file
      if front_file_ext != "png"
        errors.add(:front_file, "must be a PNG")
        return
      end

      # FileValidator checks one file per record, so give the front image a throwaway one.
      image = Mascot.new(mascot_file: front_file, file_ext: front_file_ext)
      FileValidator.new(image, front_file.path).validate(max_file_sizes: MAX_FILE_SIZES, max_width: MAX_DIMENSION, max_height: MAX_DIMENSION)
      image.errors.full_messages.each { |message| errors.add(:base, "Front image: #{message}") }
    rescue VipsCommand::Error
      errors.add(:front_file, "could not be read")
    end

    # Both images are scaled to fit the same box, so they only line up if they are the same size.
    def validate_matching_canvas
      return if errors.any?

      back = VipsCommand.dimensions(mascot_file.present? ? mascot_file.path : file_path)
      front = VipsCommand.dimensions(front_file.present? ? front_file.path : front_file_path)
      return if back == front

      errors.add(:base, "Front image must be the same size as the main image (#{front.join('x')} and #{back.join('x')})")
    rescue VipsCommand::Error
      errors.add(:base, "Could not compare the image sizes, try uploading both images again")
    end

    # Files are named after their md5, so deleting one mascot's image would break any other using it.
    def validate_files_not_shared
      if front_md5.present? && front_md5 == md5
        errors.add(:front_file, "must be different from the main image")
      end

      others = Mascot.where.not(id: id)
      errors.add(:front_file, "is already used by another mascot") if front_md5.present? && others.where(md5: front_md5).or(others.where(front_md5: front_md5)).exists?
      errors.add(:mascot_file, "is already used as another mascot's front image") if others.where(front_md5: md5).exists?
    end
  end

  def self.search(params)
    q = super
    q.order("id asc")
  end

  def serializable_hash(*)
    MascotBlueprint.render_as_hash(self).as_json
  end

  include FileMethods
end
