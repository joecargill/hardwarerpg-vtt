class CharacterBond < ApplicationRecord
  belongs_to :character, touch: true, inverse_of: :character_bonds

  scope :ordered, -> { order(:position, :id) }

  normalizes :name, with: ->(value) { value.to_s.strip }
  normalizes :description, with: ->(value) {
    text = value.to_s.strip
    if text.empty?
      nil
    else
      text.end_with?(".") ? text : "#{text}."
    end
  }

  before_validation :initialize_values_from_character, on: :create

  validates :name, presence: true, length: { maximum: 120 }
  validates :description, length: { maximum: 300 }, allow_nil: true
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :value_max, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :value, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :value_within_max

  def adjust!(delta)
    new_value = (value + delta.to_i).clamp(0, value_max)
    update!(value: new_value)
  end

  private
    def initialize_values_from_character
      return if character.nil?

      self.value_max = character.max_stat("control") if value_max.nil?
      self.value = value_max if value.nil?
    end

    def value_within_max
      return if value.nil? || value_max.nil?

      if value > value_max
        errors.add(:value, "cannot exceed max (#{value_max})")
      end
    end
end
