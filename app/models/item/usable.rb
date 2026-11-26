module Item::Usable
  extend ActiveSupport::Concern

  USES_MAX_RANGE = (1..999).freeze

  included do
    before_validation :default_uses_to_max

    validates :uses_max, numericality: { only_integer: true, in: USES_MAX_RANGE }, allow_nil: true
    validates :uses, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
    validate :uses_paired_and_within_max
    validate :condition_cannot_have_uses
  end

  def has_uses?
    uses_max.present?
  end

  def depleted?
    has_uses? && uses.to_i <= 0
  end

  def uses_label
    "#{uses}/#{uses_max}" if has_uses?
  end

  def adjust_uses!(delta)
    unless has_uses?
      errors.add(:base, "This item does not track uses")
      raise ActiveRecord::RecordInvalid, self
    end

    if trashed?
      errors.add(:base, "Trashed items cannot be edited")
      raise ActiveRecord::RecordInvalid, self
    end

    new_uses = (uses.to_i + delta.to_i).clamp(0, uses_max)
    update!(uses: new_uses)
  end

  private
    def default_uses_to_max
      self.uses = uses_max if uses.nil? && uses_max.present?
    end

    def uses_paired_and_within_max
      if uses.present? && uses_max.nil?
        errors.add(:uses_max, "must be set when uses is provided")
      elsif uses.present? && uses_max.present? && uses > uses_max
        errors.add(:uses, "cannot exceed max uses (#{uses_max})")
      end
    end

    def condition_cannot_have_uses
      return unless condition? && (uses.present? || uses_max.present?)

      errors.add(:base, "#{condition_label} cannot have uses")
    end
end
