class CharacterTrait < ApplicationRecord
  belongs_to :character, touch: true, inverse_of: :character_traits

  scope :ordered, -> { order(:position, :id) }

  normalizes :label, :value, with: ->(value) { value.to_s.strip }

  validates :label, presence: true, length: { maximum: 80 }
  validates :value, presence: true, length: { maximum: 80 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
