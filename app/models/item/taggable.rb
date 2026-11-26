module Item::Taggable
  extend ActiveSupport::Concern

  TAGS = %w[
    autofire
    blast
    concealed
    destructive
    loud
    piercing
    precise
    quiet
    reload
    retro
    shock
    shred
    slow
    smart
    static
    unreliable
  ].freeze
  TAG_LABELS = TAGS.index_with(&:itself).freeze

  included do
    has_many :item_tags, dependent: :destroy, inverse_of: :item

    validate :validate_tag_names
    after_save :persist_pending_tag_names
  end

  def tag_names
    names = if @pending_tag_names_assigned
      @pending_tag_names
    else
      item_tags.map(&:name)
    end

    names.sort_by { |name| TAGS.index(name) || TAGS.size }
  end

  def tag_names=(names)
    @pending_tag_names_assigned = true
    @pending_tag_names = Array(names)
      .map { |name| name.to_s.strip.downcase }
      .reject(&:blank?)
      .uniq
      .sort_by { |name| TAGS.index(name) || TAGS.size }
  end

  def tag_label(tag)
    TAG_LABELS[tag] || tag.to_s.downcase
  end

  def reload(*)
    @pending_tag_names_assigned = false
    @pending_tag_names = nil
    super
  end

  private
    def validate_tag_names
      current_tags = tag_names
      return if current_tags.empty?

      unknown = current_tags - TAGS
      if unknown.any?
        errors.add(:tag_names, "contains unsupported tags: #{unknown.join(', ')}")
      end

      if condition?
        errors.add(:base, "#{condition_label} cannot have tags")
      elsif petty?
        errors.add(:tag_names, "are not allowed on petty items")
      end
    end

    def persist_pending_tag_names
      return unless @pending_tag_names_assigned

      desired = @pending_tag_names
      if desired.empty?
        item_tags.delete_all
      else
        item_tags.where.not(name: desired).delete_all
        existing = item_tags.pluck(:name)
        (desired - existing).each do |tag_name|
          item_tags.create!(name: tag_name)
        end
      end

      item_tags.reset
      @pending_tag_names_assigned = false
      @pending_tag_names = nil
    end
end
