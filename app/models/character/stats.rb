module Character::Stats
  extend ActiveSupport::Concern

  MAX_ARMOR = 3

  STATS = %w[ strength dexterity willpower hp ].freeze
  STAT_LABELS = {
    "strength" => "STR",
    "dexterity" => "DEX",
    "willpower" => "WIL",
    "hp" => "HP"
  }.freeze

  included do
    STATS.each do |stat|
      validates :"#{stat}_max", numericality: { only_integer: true, greater_than_or_equal_to: 1 }
      validates :"#{stat}", numericality: { only_integer: true, greater_than_or_equal_to: 0 }
    end

    validate :current_stats_within_max
  end

  class_methods do
    def roll_stats
      str = Array.new(3) { rand(1..6) }.sum
      dex = Array.new(3) { rand(1..6) }.sum
      wil = Array.new(3) { rand(1..6) }.sum
      hp_roll = rand(1..6)

      {
        strength: str, strength_max: str,
        dexterity: dex, dexterity_max: dex,
        willpower: wil, willpower_max: wil,
        hp: hp_roll, hp_max: hp_roll
      }
    end
  end

  def inventory_full?
    pack.present? && pack.occupied_slot_count >= pack.capacity
  end

  def effective_hp
    inventory_full? ? 0 : hp
  end

  def armor
    return 0 if pack.nil?

    armor_items = pack.items.active.with_armor.to_a
    base = armor_items.select(&:base_armor?).map(&:armor_value).max || 0
    bonus = armor_items.select(&:bonus_armor?).sum(&:armor_value)
    [ base + bonus, MAX_ARMOR ].min
  end

  def effective_stat(stat)
    stat_name = validate_stat_name!(stat)
    stat_name == "hp" ? effective_hp : public_send(stat_name)
  end

  def max_stat(stat)
    stat_name = validate_stat_name!(stat)
    public_send(:"#{stat_name}_max")
  end

  def adjust_stat!(stat, delta)
    stat_name = validate_stat_name!(stat)
    return if stat_name == "hp" && inventory_full?

    new_value = (public_send(stat_name) + delta.to_i).clamp(0, max_stat(stat_name))
    update!(stat_name => new_value)
  end

  private
    def validate_stat_name!(stat)
      stat_name = stat.to_s
      raise ArgumentError, "Unknown stat: #{stat_name}" unless STATS.include?(stat_name)

      stat_name
    end

    def current_stats_within_max
      STATS.each do |stat|
        current = public_send(stat)
        maximum = public_send(:"#{stat}_max")
        next if current.nil? || maximum.nil?

        if current > maximum
          errors.add(stat, "cannot exceed #{stat.humanize} max (#{maximum})")
        end
      end
    end
end
