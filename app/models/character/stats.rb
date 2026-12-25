module Character::Stats
  extend ActiveSupport::Concern

  MAX_ARMOR = 3
  MAX_BUFFER = 3
  MIN_BASE_ATTRIBUTE = 3
  MAX_BASE_ATTRIBUTE = 18
  BASE_ATTRIBUTE_RANGE = (MIN_BASE_ATTRIBUTE..MAX_BASE_ATTRIBUTE)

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
      validates :"#{stat}_base", numericality: {
        only_integer: true,
        greater_than_or_equal_to: MIN_BASE_ATTRIBUTE,
        less_than_or_equal_to: MAX_BASE_ATTRIBUTE
      }
    end

    STATS.each do |stat|
      validates :"#{stat}_max", numericality: { only_integer: true, greater_than_or_equal_to: 1 }
      validates :"#{stat}", numericality: { only_integer: true, greater_than_or_equal_to: 0 }
    end

    validate :current_stats_within_max
  end

  class_methods do
    def roll_attribute
      Array.new(3) { rand(1..6) }.sum
    end

    def roll_stamina
      rand(1..6)
    end

    def roll_creds
      Array.new(3) { rand(1..6) }.sum * 20
    end

    def roll_stats
      bod = roll_attribute
      agl = roll_attribute
      ctl = roll_attribute
      sta = roll_stamina

      {
        body: bod, body_base: bod, body_max: bod,
        agility: agl, agility_base: agl, agility_max: agl,
        control: ctl, control_base: ctl, control_max: ctl,
        stamina: sta, stamina_max: sta
      }
    end

    def roll_profile
      roll_stats.merge(gold: roll_creds, age: roll_age, **roll_traits)
    end
  end

  def assign_profile_attributes(attributes)
    attrs = attributes.to_h.symbolize_keys
    was_at_max = persisted? ? capture_at_max_stats : {}

    assign_attributes(attrs)
    sync_profile_attribute_ceilings(attrs, was_at_max)
    sync_profile_stamina_ceiling(attrs, was_at_max)
    self
  end

  def update_profile(attributes)
    assign_profile_attributes(attributes)
    save
  end

  def inventory_full?
    pack.present? && pack.occupied_slot_count >= pack.capacity
  end

  def installed_cyberware_items(excluding: nil)
    return [] if installed_cyberware.nil?

    excluded_ids = Array(excluding).compact.filter_map(&:id)
    items = if installed_cyberware.items.loaded?
      installed_cyberware.items.select(&:active?)
    else
      installed_cyberware.items.active.to_a
    end
    excluded_ids.any? ? items.reject { |item| excluded_ids.include?(item.id) } : items
  end

  def installed_cyberware_count(excluding: nil)
    installed_cyberware_items(excluding: excluding).size
  end

  def installed_cyberware_raw_ctl_cost(excluding: nil)
    installed_cyberware_items(excluding: excluding).sum(&:effective_cyberware_ctl_cost)
  end

  def installed_cyberware_ctl_cost(excluding: nil)
    [ installed_cyberware_raw_ctl_cost(excluding: excluding), 0 ].max
  end

  def can_install_cyberware?(item = nil)
    item.nil? ? max_stat("control") > 0 : can_install_cyberware_items?(item)
  end

  def can_install_cyberware_items?(items, excluding: nil)
    candidate_items = Array(items).compact
    return true if candidate_items.empty?

    excluded = Array(excluding).compact + candidate_items
    current_net_cost = installed_cyberware_ctl_cost(excluding: excluded)
    projected_raw_cost = installed_cyberware_raw_ctl_cost(excluding: excluded) + candidate_items.sum(&:effective_cyberware_ctl_cost)
    projected_net_cost = [ projected_raw_cost, 0 ].max

    # Allow 0-cost or net-negative (offsetting) cyberware even when Max CTL is already 0.
    return true if projected_net_cost <= current_net_cost

    projected_ceiling = attribute_max_before_cyberware_cost("control", additional_items: candidate_items, excluding: excluded)
    projected_net_cost <= projected_ceiling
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
    elsif inventory_full?
      "Encumbered"
    elsif effective_stat("stamina").zero?
      "Exposed"
    end
  end

  def armor
    calculate_protection(:armor, MAX_ARMOR)
  end

  def buffer
    calculate_protection(:buffer, MAX_BUFFER)
  end

  def base_stat(stat)
    stat_name = validate_stat_name!(stat)
    return nil if stat_name == "stamina"

    public_send(:"#{stat_name}_base")
  end

  def effective_stat(stat)
    stat_name = validate_stat_name!(stat)
    return effective_stamina if stat_name == "stamina"

    [ public_send(stat_name), max_stat(stat_name) ].min
  end

  def max_stat(stat)
    stat_name = validate_stat_name!(stat)
    return stamina_max if stat_name == "stamina"

    ceiling = attribute_max_before_cyberware_cost(stat_name)
    ceiling -= installed_cyberware_ctl_cost if stat_name == "control"
    [ ceiling, 0 ].max
  end

  def attribute_max_before_cyberware_cost(stat, additional_items: [], excluding: nil)
    stat_name = stat.to_s
    raise ArgumentError, "Unknown attribute: #{stat_name}" unless ATTRIBUTES.include?(stat_name)

    stored_max = public_send(:"#{stat_name}_max")
    modifier_items = active_attribute_modifier_items(excluding: excluding) + Array(additional_items).compact
    kind_attr = :"#{stat_name}_modifier_kind"
    value_attr = :"#{stat_name}_modifier_value"

    set_values = []
    delta_sum = 0
    modifier_items.each do |item|
      kind = item.public_send(kind_attr)
      value = item.public_send(value_attr)
      next if kind.blank? || value.nil?

      if kind == "set"
        set_values << value
      else
        delta_sum += value
      end
    end

    ([ stored_max ] + set_values).max + delta_sum
  end

  def adjust_stat!(stat, delta)
    stat_name = validate_stat_name!(stat)
    return if stat_name == "stamina" && inventory_full?

    new_value = (effective_stat(stat_name) + delta.to_i).clamp(0, max_stat(stat_name))
    update!(stat_name => new_value)
  end

  def apply_base_attribute_improvement!(stat, amount)
    stat_name = stat.to_s
    raise ArgumentError, "Unknown base attribute: #{stat}" unless ATTRIBUTES.include?(stat_name)

    old_base = public_send(:"#{stat_name}_base")
    new_base = [ old_base + amount.to_i, MAX_BASE_ATTRIBUTE ].min
    delta = new_base - old_base
    return [ old_base, old_base ] if delta <= 0

    was_at_max = (effective_stat(stat_name) == max_stat(stat_name))
    new_max_col = public_send(:"#{stat_name}_max") + delta
    self[:"#{stat_name}_max"] = new_max_col
    new_effective_max = max_stat(stat_name)
    new_current = was_at_max ? new_effective_max : [ public_send(stat_name), new_effective_max ].min

    update!(
      :"#{stat_name}_base" => new_base,
      :"#{stat_name}_max" => new_max_col,
      stat_name => new_current
    )

    [ old_base, new_base ]
  end

  def apply_stamina_max_improvement!(new_max)
    old_max = stamina_max
    target_max = new_max.to_i
    return [ old_max, old_max ] if target_max <= old_max

    was_at_max = (stamina == old_max)
    update!(
      stamina_max: target_max,
      stamina: was_at_max ? target_max : stamina
    )

    [ old_max, target_max ]
  end

  private
    def capture_at_max_stats
      {
        "body" => effective_stat("body") == max_stat("body"),
        "agility" => effective_stat("agility") == max_stat("agility"),
        "control" => effective_stat("control") == max_stat("control"),
        "stamina" => stamina == stamina_max
      }
    end

    def sync_profile_attribute_ceilings(attrs, was_at_max)
      ATTRIBUTES.each do |stat|
        base_key = :"#{stat}_base"
        next unless attrs.key?(base_key)

        if valid_base_attribute_integer?(base_key)
          new_base = public_send(base_key)
          self[:"#{stat}_max"] = new_base

          if new_record?
            self[stat] = new_base
          else
            effective_max = max_stat(stat)
            self[stat] = was_at_max[stat] ? effective_max : [ public_send(stat), effective_max ].min
          end
        elsif new_record?
          # Keep *_max and current valid so only *_base reports a validation error.
          self[:"#{stat}_max"] = MIN_BASE_ATTRIBUTE
          self[stat] = MIN_BASE_ATTRIBUTE
        else
          restore_attribute!(:"#{stat}_max")
          restore_attribute!(stat)
        end
      end
    end

    def sync_profile_stamina_ceiling(attrs, was_at_max)
      return unless attrs.key?(:stamina_max)

      if valid_positive_integer_attribute?(:stamina_max)
        self.stamina = if new_record? || was_at_max["stamina"]
          stamina_max
        else
          [ stamina, stamina_max ].min
        end
      elsif new_record?
        self.stamina = 0
      else
        restore_attribute!(:stamina)
      end
    end

    def valid_base_attribute_integer?(attr_name)
      value = parse_integer_attribute(attr_name)
      value.present? && BASE_ATTRIBUTE_RANGE.include?(value)
    end

    def valid_positive_integer_attribute?(attr_name)
      value = parse_integer_attribute(attr_name)
      value.present? && value >= 1
    end

    def parse_integer_attribute(attr_name)
      raw = public_send(:"#{attr_name}_before_type_cast")
      return nil if raw.blank?

      Integer(raw.to_s.strip, 10)
    rescue ArgumentError
      nil
    end

    def validate_stat_name!(stat)
      stat_name = stat.to_s
      raise ArgumentError, "Unknown stat: #{stat_name}" unless STATS.include?(stat_name)

      stat_name
    end

    def current_stats_within_max
      STATS.each do |stat|
        next if persisted? && !will_save_change_to_attribute?(stat)

        current = public_send(stat)
        maximum = stat == "stamina" ? stamina_max : [ public_send(:"#{stat}_max"), max_stat(stat) ].max
        next if current.nil? || maximum.nil?

        if current > maximum
          errors.add(stat, "cannot exceed #{stat.humanize} max (#{maximum})")
        end
      end
    end

    def active_attribute_modifier_items(excluding: nil)
      excluded_ids = Array(excluding).compact.filter_map(&:id)
      items = []

      if pack.present?
        pack_items = if pack.items.loaded?
          pack.items.select { |item| item.active? && !item.cyberware? && item.equipped? && item.has_attribute_modifiers? }
        else
          pack.items.active.where.not(item_category: "cyberware").where(equipped: true).select(&:has_attribute_modifiers?)
        end
        items.concat(pack_items)
      end

      items.concat(installed_cyberware_items.select(&:has_attribute_modifiers?))
      excluded_ids.any? ? items.reject { |item| excluded_ids.include?(item.id) } : items
    end

    def calculate_protection(type, cap)
      items = active_protection_items(type)
      kind_attr = :"#{type}_kind"
      value_attr = :"#{type}_value"

      base = items.select { |item| item.public_send(kind_attr) == "base" }.map(&value_attr).max || 0
      bonus = items.select { |item| item.public_send(kind_attr) == "bonus" }.sum(&value_attr)
      [ base + bonus, cap ].min
    end

    # Cyberware in the pack is carried, not installed, so only non-cyberware pack items
    # and items inside Installed Cyberware contribute to Armor and Buffer.
    def active_protection_items(type)
      items = []
      predicate = :"#{type}?"
      scope = :"with_#{type}"

      if pack.present?
        pack_items = if pack.items.loaded?
          pack.items.select { |item| item.active? && !item.cyberware? && item.equipped? && item.public_send(predicate) }
        else
          pack.items.active.where.not(item_category: "cyberware").public_send(scope).where(equipped: true).to_a
        end
        items.concat(pack_items)
      end

      if installed_cyberware.present?
        cyberware_items = if installed_cyberware.items.loaded?
          installed_cyberware.items.select { |item| item.active? && item.public_send(predicate) }
        else
          installed_cyberware.items.active.public_send(scope).to_a
        end
        items.concat(cyberware_items)
      end

      items
    end
end
