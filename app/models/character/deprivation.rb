module Character::Deprivation
  extend ActiveSupport::Concern

  def deprive!
    update!(deprived: true)
  end

  def undeprive!
    update!(deprived: false)
  end

  # Deprived characters cannot recover Stamina, Attributes, or Fatigue slots by resting.
  def recovery_blocked_by_deprivation?
    deprived?
  end
end
