class Character::Draft
  include ActiveModel::Model
  include ActiveModel::Attributes

  STARTER_WEAPONS = %w[
    combat-knife
    deftech-m9-justice-stun-baton
    machete
    baseball-bat
    cheapmart-selfguard-pistol
    euroarms-directive-pistol
    volkov-streetshot-pistol
    sw-409-tactical-revolver
    volkov-viper-smg
    cheapmart-autoshot-assault-rifle
    sw-buckshot-double-barrel-shotgun
  ].freeze

  AMMO_BY_GROUP = {
    "Handguns" => "handgun-ammo",
    "Rifles" => "rifle-ammo",
    "Shotguns" => "shotgun-ammo"
  }.freeze

  STARTER_ARMOR = %w[ helmet riot-shield kevlar-vest ].freeze
  STARTER_MEDICAL = %w[ medkit stimpak ].freeze
  STARTER_GEAR = %w[
    flashlight
    paracord
    crowbar
    grappling-hook
    mechanical-lockpick-kit
    electronic-lockpick-kit
    cutting-torch
    breathing-mask
    ultraglue
    superlube
    noisemaker
    keycard-skimmer
    taser
    backpack
  ].freeze
  STARTER_PETTY = %w[
    lighter
    zip-ties
    magnesium-strip
    credchip-empty
    datachip-empty
    drug-nebulizer
  ].freeze
  STARTER_CYBERWARE = %w[
    cybereyes
    omnihand
    subpocket
    surgical-claw
    reinforced-tendons
    molly-razors
    cybernetic-limb
    synthetic-skin
    glamour-hair
  ].freeze

  attribute :name, :string
  attribute :body_base, :integer
  attribute :agility_base, :integer
  attribute :control_base, :integer
  attribute :stamina_max, :integer
  attribute :gold, :integer
  attribute :pack_item_keys, default: -> { [] }
  attribute :petty_item_keys, default: -> { [] }
  attribute :installed_cyberware_keys, default: -> { [] }

  def self.roll(name: nil)
    stats = Character.roll_stats
    weapon_key = STARTER_WEAPONS.sample
    weapon_entry = CatalogItem.find(weapon_key)
    ammo_key = AMMO_BY_GROUP[weapon_entry&.group]

    pack_keys = [ weapon_key, ammo_key, STARTER_ARMOR.sample, STARTER_MEDICAL.sample, *STARTER_GEAR.sample(2) ].compact

    new(
      name: name.to_s.strip.presence,
      body_base: stats[:body_base],
      agility_base: stats[:agility_base],
      control_base: stats[:control_base],
      stamina_max: stats[:stamina_max],
      gold: Array.new(3) { rand(1..6) }.sum * 20,
      pack_item_keys: pack_keys,
      petty_item_keys: STARTER_PETTY.sample(2),
      installed_cyberware_keys: [ STARTER_CYBERWARE.sample ]
    )
  end

  def self.from_token(token, name: nil)
    payload = verifier.verify(token, purpose: :character_draft)
    attrs = payload.symbolize_keys.slice(
      :body_base,
      :agility_base,
      :control_base,
      :stamina_max,
      :gold,
      :pack_item_keys,
      :petty_item_keys,
      :installed_cyberware_keys
    )
    new(**attrs, name: name.to_s.strip.presence)
  end

  def self.verifier
    Rails.application.message_verifier(:character_draft)
  end
  private_class_method :verifier

  def to_token
    self.class.send(:verifier).generate(
      {
        body_base: body_base,
        agility_base: agility_base,
        control_base: control_base,
        stamina_max: stamina_max,
        gold: gold,
        pack_item_keys: Array(pack_item_keys),
        petty_item_keys: Array(petty_item_keys),
        installed_cyberware_keys: Array(installed_cyberware_keys)
      },
      purpose: :character_draft
    )
  end

  def pack_items
    @pack_items ||= Array(pack_item_keys).filter_map { |key| CatalogItem.find(key) }
  end

  def petty_items
    @petty_items ||= Array(petty_item_keys).filter_map { |key| CatalogItem.find(key) }
  end

  def installed_cyberware_items
    @installed_cyberware_items ||= Array(installed_cyberware_keys).filter_map { |key| CatalogItem.find(key) }
  end

  def occupied_slot_count
    pack_items.sum { |entry| entry.bulky ? 2 : 1 }
  end

  def effective_control_max
    [ control_base.to_i - installed_cyberware_items.size, 0 ].max
  end

  def armor
    calculate_protection("armor", Character::Stats::MAX_ARMOR)
  end

  def buffer
    calculate_protection("buffer", Character::Stats::MAX_BUFFER)
  end

  def create_for!(party:, user:)
    character = party.build_character_for(
      user: user,
      name: name.to_s.strip,
      gold: gold,
      body: body_base,
      body_base: body_base,
      body_max: body_base,
      agility: agility_base,
      agility_base: agility_base,
      agility_max: agility_base,
      control: effective_control_max,
      control_base: control_base,
      control_max: control_base,
      stamina: stamina_max,
      stamina_max: stamina_max
    )

    Character.transaction do
      character.save!
      installed_cyberware_items.each { |entry| character.installed_cyberware.add_catalog_item!(entry) }
      pack_items.each do |entry|
        character.pack.add_catalog_item!(
          entry,
          equipped: entry.protection_type.present? && entry.item_category != "cyberware"
        )
      end
      petty_items.each { |entry| character.pack.add_catalog_item!(entry, petty: true) }
    end

    character
  end

  private
    def calculate_protection(type, cap)
      active_entries = pack_items.reject { |e| e.item_category == "cyberware" } + installed_cyberware_items
      matching = active_entries.select { |e| e.item_category == "protection" || (e.item_category == "cyberware" && e.protection_type.present?) }
      matching = matching.select { |e| e.protection_type == type && e.protection_option.present? }

      base = matching.reject { |e| e.protection_option.start_with?("+") }.map { |e| e.protection_option.to_i }.max || 0
      bonus = matching.select { |e| e.protection_option.start_with?("+") }.sum { |e| e.protection_option.delete_prefix("+").to_i }
      [ base + bonus, cap ].min
    end
end
