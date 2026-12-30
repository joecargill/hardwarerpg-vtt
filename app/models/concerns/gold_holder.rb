module GoldHolder
  extend ActiveSupport::Concern

  included do
    validates :gold, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  end

  def adjust_gold!(delta)
    update!(gold: [ gold + delta.to_i, 0 ].max)
  end

  def set_gold!(amount)
    cleaned = amount.to_s.delete(",")
    update!(gold: [ cleaned.to_i, 0 ].max)
  end
end
