module Character::Stats
  extend ActiveSupport::Concern

  MAX_ARMOR = 3
  MAX_BUFFER = 3

  ATTRIBUTES = %w[ body agility control ].freeze
  STATS = %w[ body agility control stamina ].freeze
  STAT_LABELS = {
    "body" => "BOD",
    "agility" => "AGL",
    "control" => "CTL",
    "stamina" => "Stamina"
  }.freeze

  included do
    ATTRIBUTES.each do |stat|
      validates :"#{stat}_base", numericality: { only_integer: true, greater_than_or_equal_to: 1 }
    end

    STATS.each do |stat|
      validates :"#{stat}_max", numericality: { only_integer: true, greater_than_or_equal_to: 1 }
      validates :"#{stat}", numericality: { only_integer: true, greater_than_or_equal_to: 0 }
    end

    validate :current_stats_within_max
  end

  class_methods do
    def roll_stats
      bod = Array.new(3) { rand(1..6) }.sum
      agl = Array.new(3) { rand(1..6) }.sum
      ctl = Array.new(3) { rand(1..6) }.sum
      sta = rand(1..6)

      {
        body: bod, body_base: bod, body_max: bod,
        agility: agl, agility_base: agl, agility_max: agl,
        control: ctl, control_base: ctl, control_max: ctl,
        stamina: sta, stamina_max: sta
      }
    end
  end

  def inventory_full?
    pack.present? && pack.occupied_slot_count >= pack.capacity
  end

  def installed_cyberware_count
    return 0 if installed_cyberware.nil?

    if installed_cyberware.items.loaded?
      installed_cyberware.items.count(&:active?)
    else
      installed_cyberware.items.active.count
    end
  end

  def effective_stamina
    inventory_full? ? 0 : stamina
  end

  def status_alert
    if effective_stat("body").zero?
      "Dead"
    elsif effective_stat("control").zero?
      "Cyberpsychosis"
    elsif effective_stat("agility").zero?
      "Paralyzed"
    elsif effective_stat("stamina").zero?
      "Encumbered"
    end
  end

  def armor
    calculate_protection("armor", MAX_ARMOR)
  end

  def buffer
    calculate_protection("buffer", MAX_BUFFER)
  end

  def base_stat(stat)
    stat_name = validate_stat_name!(stat)
    return nil if stat_name == "stamina"

    public_send(:"#{stat_name}_base")
  end

  def effective_stat(stat)
    stat_name = validate_stat_name!(stat)
    case stat_name
    when "stamina"
      effective_stamina
    when "control"
      [ control, max_stat("control") ].min
    else
      public_send(stat_name)
    end
  end

  def max_stat(stat)
    stat_name = validate_stat_name!(stat)
    if stat_name == "control"
      [ control_max - installed_cyberware_count, 0 ].max
    else
      public_send(:"#{stat_name}_max")
    end
  end

  def adjust_stat!(stat, delta)
    stat_name = validate_stat_name!(stat)
    return if stat_name == "stamina" && inventory_full?

    new_value = (effective_stat(stat_name) + delta.to_i).clamp(0, max_stat(stat_name))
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

    def calculate_protection(type, cap)
      items = active_protection_items(type)
      base = items.select(&:base_protection?).map(&:protection_value).max || 0
      bonus = items.select(&:bonus_protection?).sum(&:protection_value)
      [ base + bonus, cap ].min
    end

    # Cyberware in the pack is carried, not installed, so only non-cyberware pack items
    # and items inside Installed Cyberware contribute to Armor and Buffer.
    def active_protection_items(type)
      items = []

      if pack.present?
        pack_items = if pack.items.loaded?
          pack.items.select { |item| item.active? && !item.cyberware? && item.protection? && item.equipped? && item.protection_type == type }
        else
          pack.items.active.where.not(item_category: "cyberware").with_protection.where(equipped: true, protection_type: type).to_a
        end
        items.concat(pack_items)
      end

      if installed_cyberware.present?
        cyberware_items = if installed_cyberware.items.loaded?
          installed_cyberware.items.select { |item| item.active? && item.protection? && item.protection_type == type }
        else
          installed_cyberware.items.active.with_protection.where(protection_type: type).to_a
        end
        items.concat(cyberware_items)
      end

      items
    end
end
