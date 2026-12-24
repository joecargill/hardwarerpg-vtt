class CharacterTrait < ApplicationRecord
  DEFAULT_LABEL = "Custom"

  belongs_to :character, touch: true, inverse_of: :character_traits

  scope :ordered, -> { order(:position, :id) }

  normalizes :value, with: ->(value) {
    text = value.to_s.strip
    text.empty? || text.end_with?(".") ? text : "#{text}."
  }

  before_validation :assign_fixed_label

  validates :label, presence: true, inclusion: { in: [ DEFAULT_LABEL ] }
  validates :value, presence: true, length: { maximum: 80 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  private
    def assign_fixed_label
      self.label = DEFAULT_LABEL
    end
end
