module Item::Fatigable
  extend ActiveSupport::Concern

  included do
    scope :fatigues, -> { where(fatigue: true) }
    scope :non_fatigues, -> { where(fatigue: false) }

    validate :fatigue_cannot_be_condition
    validate :fatigue_only_in_character_pack
    validate :fatigue_cannot_be_petty_or_bulky
    validate :fatigue_cannot_be_trashed
    validate :fatigue_cannot_have_item_traits
  end

  private
    def fatigue_cannot_be_condition
      return unless fatigue? && condition?

      errors.add(:base, "Fatigue cannot also be a condition")
    end

    def fatigue_only_in_character_pack
      return unless fatigue? && container.present? && !container.character_pack?

      errors.add(:base, "Fatigue can only be added to a character inventory")
    end

    def fatigue_cannot_be_petty_or_bulky
      return unless fatigue? && (petty? || bulky?)

      errors.add(:base, "Fatigue cannot be petty or bulky")
    end

    def fatigue_cannot_be_trashed
      return unless fatigue? && trashed?

      errors.add(:base, "Fatigue cannot be trashed")
    end

    def fatigue_cannot_have_item_traits
      return unless fatigue?

      errors.add(:base, "Fatigue cannot have a die") if die_sides.present? || dual_wield?
      errors.add(:base, "Fatigue cannot have a trigger") if trigger_die_sides.present? || trigger_effect.present?
      errors.add(:base, "Fatigue cannot have a description") if description.present?
      errors.add(:base, "Fatigue cannot be equipped") if equipped?
    end
end
