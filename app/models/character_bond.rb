class CharacterBond < ApplicationRecord
  belongs_to :character, touch: true, inverse_of: :character_bonds

  scope :ordered, -> { order(:position, :id) }

  normalizes :description, with: ->(value) { value.to_s.strip }

  validates :description, presence: true, length: { maximum: 300 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
