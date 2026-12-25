class CatalogItem < Data.define(
  :key,
  :name,
  :source,
  :group,
  :item_category,
  :die_sides,
  :dual_wield,
  :trigger_die_sides,
  :trigger_effect,
  :armor_option,
  :buffer_option,
  :body_modifier_option,
  :agility_modifier_option,
  :control_modifier_option,
  :cyberware_ctl_cost,
  :cyberware_subtypes,
  :uses_max,
  :bulky,
  :petty,
  :tag_names,
  :description,
  :price
)
  SOURCES = %w[ armory equipment cyberware hacks prototypes ].freeze
  SOURCE_LABELS = {
    "armory" => "Armory",
    "equipment" => "Equipment",
    "cyberware" => "Cyberware",
    "hacks" => "Hacks",
    "prototypes" => "Prototypes"
  }.freeze

  def self.all
    @all ||= load_all
  end

  def self.reload!
    @all = load_all
  end

  def self.grouped
    all.group_by(&:group_label)
  end

  def self.find(key)
    all.find { |item| item.key == key.to_s }
  end

  def self.form_payloads(cyberware_only: false)
    entries = cyberware_only ? all.select { |item| item.item_category == "cyberware" } : all
    entries.map(&:to_form_payload)
  end

  def self.load_all
    SOURCES.flat_map do |source|
      path = Rails.root.join("config/catalog/#{source}.yml")
      entries = YAML.safe_load_file(path) || []
      entries.map do |attrs|
        new(
          key: attrs.fetch("key"),
          name: attrs.fetch("name"),
          source: source,
          group: attrs["group"],
          item_category: attrs.fetch("item_category"),
          die_sides: attrs["die_sides"],
          dual_wield: attrs.fetch("dual_wield", false) == true,
          trigger_die_sides: attrs["trigger_die_sides"],
          trigger_effect: attrs["trigger_effect"],
          armor_option: attrs["armor_option"],
          buffer_option: attrs["buffer_option"],
          body_modifier_option: attrs["body_modifier_option"],
          agility_modifier_option: attrs["agility_modifier_option"],
          control_modifier_option: attrs["control_modifier_option"],
          cyberware_ctl_cost: attrs["cyberware_ctl_cost"],
          cyberware_subtypes: Array(attrs["cyberware_subtypes"]).map(&:to_s).freeze,
          uses_max: attrs["uses_max"],
          bulky: attrs.fetch("bulky", false) == true,
          petty: attrs.fetch("petty", false) == true,
          tag_names: Array(attrs["tag_names"]).map(&:to_s).freeze,
          description: attrs["description"],
          price: attrs["price"]
        )
      end
    end.freeze
  end
  private_class_method :load_all

  def source_label
    SOURCE_LABELS.fetch(source, source.titleize)
  end

  def group_label
    group.present? ? "#{source_label} — #{group}" : source_label
  end

  def traits_list
    traits = []
    if die_sides.present?
      traits << (dual_wield ? "d#{die_sides}+d#{die_sides}" : "d#{die_sides}")
    end
    traits << "Trigger d#{trigger_die_sides}" if trigger_die_sides.present?
    traits << "#{armor_option} Armor" if armor_option.present?
    traits << "#{buffer_option} Buffer" if buffer_option.present?
    [
      [ body_modifier_option, "BOD" ],
      [ agility_modifier_option, "AGL" ],
      [ control_modifier_option, "CTL" ]
    ].each do |option, short_label|
      next if option.blank?

      traits << (option.to_s.start_with?("=") ? "Max #{short_label} #{option.to_s.delete_prefix('=')}" : "#{option} #{short_label}")
    end
    if item_category == "cyberware" && !cyberware_ctl_cost.nil? && cyberware_ctl_cost != Item::Modifiable::DEFAULT_CYBERWARE_CTL_COST
      traits << if cyberware_ctl_cost.zero?
        "0 Max CTL"
      elsif cyberware_ctl_cost.positive?
        "#{cyberware_ctl_cost} Max CTL"
      else
        "+#{cyberware_ctl_cost.abs} CTL Offset"
      end
    end
    traits << "x#{uses_max}" if uses_max.present?
    traits << "bulky" if bulky
    traits << "petty" if petty
    traits.concat(tag_names)
    traits
  end

  def traits_summary
    traits_list.join(" · ").presence
  end

  def option_label
    traits = traits_list
    traits.any? ? "#{name} (#{traits.join(', ')})" : name
  end

  def to_form_payload
    {
      key: key,
      name: name,
      group_label: group_label,
      traits_summary: traits_summary,
      description: description,
      item_category: item_category,
      cyberware_subtypes: cyberware_subtypes,
      die_sides: die_sides,
      dual_wield: dual_wield,
      trigger_die_sides: trigger_die_sides,
      trigger_effect: trigger_effect,
      armor_option: armor_option,
      buffer_option: buffer_option,
      body_modifier_option: body_modifier_option,
      agility_modifier_option: agility_modifier_option,
      control_modifier_option: control_modifier_option,
      cyberware_ctl_cost: cyberware_ctl_cost,
      uses_max: uses_max,
      bulky: bulky,
      petty: petty,
      tag_names: tag_names
    }
  end
end
