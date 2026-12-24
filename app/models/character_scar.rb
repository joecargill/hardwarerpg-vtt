class CharacterScar < ApplicationRecord
  belongs_to :character, touch: true

  validates :condition_kind, inclusion: { in: Item::Conditionable::CONDITION_KINDS }
  validates :condition_source, inclusion: { in: Item::Conditionable::CONDITION_SOURCES }
  validates :description, presence: true, length: { maximum: 200 }
  validates :stat_gain_stat, inclusion: { in: Character::Stats::STATS }, allow_nil: true
  validates :stat_gain_delta, numericality: { only_integer: true, other_than: 0 }, allow_nil: true
  validate :stat_gain_fields_paired

  def wound?
    condition_kind == "wound"
  end

  def strain?
    condition_kind == "strain"
  end

  def stat_gain_label
    return nil unless stat_gain_stat.present? && stat_gain_delta.present? && !stat_gain_delta.zero?

    sign = stat_gain_delta.positive? ? "+" : ""
    label = Character::Stats::STAT_LABELS.fetch(stat_gain_stat)
    "#{sign}#{stat_gain_delta} #{label}"
  end

  def record_stat_gain!(stat:, delta:)
    change = delta.to_i
    return if change.zero?

    update!(stat_gain_stat: stat.to_s, stat_gain_delta: change)
  end

  private
    def stat_gain_fields_paired
      return if stat_gain_stat.present? == stat_gain_delta.present?

      errors.add(:base, "Stat gain stat and delta must both be present or both be blank")
    end
end
