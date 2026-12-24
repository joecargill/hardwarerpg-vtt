class CharacterBond < ApplicationRecord
  belongs_to :character, touch: true, inverse_of: :character_bonds

  scope :ordered, -> { order(:position, :id) }

  normalizes :description, with: ->(value) {
    text = value.to_s.strip
    text.empty? || text.end_with?(".") ? text : "#{text}."
  }

  validates :description, presence: true, length: { maximum: 300 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
