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

  def update_gold!(gold: nil, delta: nil, amount: nil, operation: nil)
    if delta.present?
      adjust_gold!(delta)
    elsif amount.present?
      cleaned = amount.to_s.delete(",").to_i.abs
      signed_delta = operation.to_s == "remove" ? -cleaned : cleaned
      adjust_gold!(signed_delta)
    else
      set_gold!(gold)
    end
  end
end
