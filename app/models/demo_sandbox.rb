class DemoSandbox
  PLAYER_EMAIL = "demo@hardwarerpg.test"
  GM_EMAIL = "demo-gm@hardwarerpg.test"
  TEAMMATE_EMAIL = "demo-teammate@hardwarerpg.test"
  PARTY_NAME = "The Neon Jackals"

  def self.enabled?
    ActiveModel::Type::Boolean.new.cast(
      ENV.fetch("DEMO_MODE", Rails.env.development? || Rails.env.test?)
    ) == true
  end

  def self.player
    User.find_by(email_address: PLAYER_EMAIL, demo: true)
  end

  def self.party
    Party.where(demo: true).order(:id).first
  end

  def self.ensure_ready!
    current_player = player
    current_party = party
    if current_player && current_party && current_party.player?(current_player)
      return [ current_player, current_party ]
    end

    reset!
  rescue ActiveRecord::RecordNotUnique
    [ player, party ]
  end

  def self.reset!
    ActiveRecord::Base.transaction do
      demo_user_ids = User.where(demo: true).select(:id)
      Session.where(user_id: demo_user_ids).delete_all
      Party.where(demo: true).find_each(&:destroy!)
      PartyMembership.where(user_id: demo_user_ids).destroy_all

      demo_player = upsert_demo_user!(email_address: PLAYER_EMAIL, name: "Demo Player")
      demo_gm = upsert_demo_user!(email_address: GM_EMAIL, name: "Demo GM")
      demo_teammate = upsert_demo_user!(email_address: TEAMMATE_EMAIL, name: "Naomi's Player")

      demo_party = Party.create!(name: PARTY_NAME, gold: 2400, demo: true)
      demo_party.party_memberships.create!(user: demo_gm, role: :game_master)
      demo_party.party_memberships.create!(user: demo_player, role: :player)
      demo_party.party_memberships.create!(user: demo_teammate, role: :player)

      populate_party!(demo_party, demo_player: demo_player, demo_teammate: demo_teammate)

      [ demo_player, demo_party ]
    end
  end

  def self.upsert_demo_user!(email_address:, name:)
    random_password = SecureRandom.hex(32)
    user = User.find_or_initialize_by(email_address: email_address)
    user.assign_attributes(
      name: name,
      theme: "light",
      demo: true,
      password: random_password,
      password_confirmation: random_password
    )
    user.save!
    user
  end
  private_class_method :upsert_demo_user!

  def self.populate_party!(party, demo_player:, demo_teammate:)
    heavy = party.characters.create!(
      name: "Tomasz Kowalski",
      background: "nomad",
      gold: 350,
      user: demo_player,
      body: 15, body_base: 15, body_max: 15,
      agility: 12, agility_base: 12, agility_max: 12,
      control: 7, control_base: 9, control_max: 9,
      stamina: 5, stamina_max: 5,
      age: 34,
      physique: "Brawny", skin: "Scarred", hair: "Bald", face: "Square",
      speech: "Booming", clothing: "Frayed", virtue: "Courageous", vice: "Aggressive",
      character_traits_attributes: [
        { value: "Former Onizuka dockside security with a faded badge tattoo on his forearm.", position: 0 },
        { value: "Cracks his knuckles whenever a negotiation starts going sideways.", position: 1 }
      ]
    )

    hacker = party.characters.create!(
      name: "Naomi Sato",
      background: "street_kid",
      gold: 520,
      user: demo_teammate,
      body: 8, body_base: 8, body_max: 8,
      agility: 11, agility_base: 11, agility_max: 11,
      control: 14, control_base: 16, control_max: 16,
      stamina: 3, stamina_max: 3,
      age: 25,
      physique: "Lanky", skin: "Tattooed", hair: "Braided", face: "Sharp",
      speech: "Precise", clothing: "Antique", virtue: "Serene", vice: "Vengeful",
      character_traits_attributes: [
        { value: "Taps packet-timing rhythms against her Cyberdeck casing when thinking.", position: 0 },
        { value: "Keeps her late sister's encrypted data-locket tucked inside her collar.", position: 1 }
      ]
    )

    infiltrator = party.characters.create!(
      name: "Elena Vance",
      background: "corpo",
      gold: 180,
      body: 9, body_base: 9, body_max: 9,
      agility: 15, agility_base: 15, agility_max: 15,
      control: 9, control_base: 11, control_max: 11,
      stamina: 4, stamina_max: 4,
      age: 29,
      physique: "Athletic", skin: "Weathered", hair: "Wispy", face: "Chiseled",
      speech: "Whispery", clothing: "Elegant", virtue: "Cautious", vice: "Deceitful",
      character_traits_attributes: [
        { value: "Counts exits and rooftop sightlines before sitting down in any room.", position: 0 },
        { value: "Carries a fresh gunshot scar from a botched extraction in Sector 4.", position: 1 }
      ]
    )

    heavy.installed_cyberware.add_catalog_item!("subdermal-armor")
    heavy.installed_cyberware.add_catalog_item!("pain-editor")
    heavy.installed_cyberware.items.reset
    [
      { name: "Naomi Sato", description: "Pulled Naomi Sato out of a blown data-vault raid and still watches her back when she jacks in." },
      { name: "Dr. Chen", description: "Owes back-alley ripperdoc Dr. Chen 800 Creds for his Subdermal Armor maintenance." },
      { name: "Elena Vance", description: "Distrusts Elena Vance's quiet exits, though she has never left him pinned down." }
    ].each_with_index do |bond, position|
      heavy.character_bonds.create!(name: bond[:name], description: bond[:description], position: position)
    end

    heavy.pack.add_catalog_item!("onizuka-antibody-combat-shotgun", slot_position: 0)
    heavy.pack.add_catalog_item!("combat-jacket", slot_position: 2, equipped: true)
    heavy.pack.add_catalog_item!("riot-shield", slot_position: 3, equipped: true)
    heavy.pack.add_catalog_item!("combat-knife", slot_position: 4)
    heavy.pack.add_catalog_item!("shotgun-ammo", slot_position: 5)
    heavy.pack.add_catalog_item!("shredder-mod", slot_position: 6)
    heavy.pack.add_catalog_item!("frag-grenade", slot_position: 7)
    heavy.pack.add_catalog_item!("medkit", slot_position: 8, uses: 2)
    heavy.pack.add_catalog_item!("lighter")
    heavy.pack.add_catalog_item!("credchip-empty")
    heavy.pack.add_catalog_item!("magnesium-strips", uses: 2)

    discarded = heavy.pack.add_catalog_item!("stimpak", slot_position: 9, uses: 0)
    discarded.trash!

    hacker.installed_cyberware.add_catalog_item!("self-ice")
    hacker.installed_cyberware.add_catalog_item!("cybereyes")
    hacker.installed_cyberware.items.reset
    [
      { name: "Kuang Security Chief", description: "Hunting the Kuang Systems security chief who burned her sister's neural rig." },
      { name: "Tomasz Kowalski", description: "Trusts Tomasz Kowalski to hold a doorway long enough for her to pull the payload." },
      { name: "Vesper", description: "Trades black-market ICE breakers with an anonymous broker known only as Vesper." }
    ].each_with_index do |bond, position|
      hacker.character_bonds.create!(name: bond[:name], description: bond[:description], position: position)
    end

    hacker.pack.add_catalog_item!("kuang-mk1-cyberdeck", slot_position: 0, equipped: true)
    hacker.pack.add_catalog_item!("optic-reset", slot_position: 1)
    hacker.pack.add_catalog_item!("system-shock", slot_position: 2)
    hacker.pack.add_catalog_item!("ping", slot_position: 3)
    hacker.pack.add_catalog_item!("euroarms-directive-pistol", slot_position: 4)
    hacker.pack.add_catalog_item!("handgun-ammo", slot_position: 5)
    hacker.pack.add_catalog_item!("electronic-lockpick-kit", slot_position: 6)
    hacker.pack.add_catalog_item!("helmet", slot_position: 7, equipped: true)
    hacker.pack.add_catalog_item!("datachip-empty")
    hacker.pack.add_catalog_item!("credchip-empty")

    infiltrator.installed_cyberware.add_catalog_item!("smartlink")
    infiltrator.installed_cyberware.add_catalog_item!("reinforced-tendons")
    infiltrator.installed_cyberware.items.reset
    [
      { name: "DefTech Handler", description: "Hiding a corporate extraction dossier that could sink her former DefTech handler." },
      { name: "Naomi Sato", description: "Uses Naomi Sato's scrubbed identities to stay off orbital transit watchlists." },
      { name: "Fixer Rook", description: "Owes Fixer Rook one unasked-for favor for the safe house in the lower sprawl." }
    ].each_with_index do |bond, position|
      infiltrator.character_bonds.create!(name: bond[:name], description: bond[:description], position: position)
    end

    infiltrator.pack.add_catalog_item!("deftech-r7-intercess-sniper-rifle", slot_position: 0)
    infiltrator.pack.add_catalog_item!("aegis-vector-smart-pistol", slot_position: 2)
    infiltrator.pack.add_catalog_item!("helmet", slot_position: 3, equipped: true)
    infiltrator.pack.add_catalog_item!("rifle-ammo", slot_position: 4)
    infiltrator.pack.add_catalog_item!("handgun-ammo", slot_position: 5)
    infiltrator.pack.add_catalog_item!("grappling-hook", slot_position: 6)
    infiltrator.pack.add_catalog_item!("breathing-mask", slot_position: 7)
    infiltrator.pack.add_catalog_item!("zip-ties")
    infiltrator.add_condition!(:wound, value: 2, source: "gunshot")

    motorcycle = party.create_container_from_preset!("motorcycle")
    car        = party.create_container_from_preset!("car")
    van        = party.create_container_from_preset!("van")
    vault      = party.create_container_from_preset!("vault")

    motorcycle.add_catalog_item!("smoke-grenade", slot_position: 0)
    motorcycle.add_catalog_item!("paracord", slot_position: 1)

    car.add_catalog_item!("kevlar-vest", slot_position: 0)
    car.add_catalog_item!("crowbar", slot_position: 1)
    car.add_catalog_item!("stimpak", slot_position: 2, uses: 3)
    car.add_catalog_item!("flashlight", slot_position: 3)

    van.add_catalog_item!("kuang-x20-assault-rifle", slot_position: 0)
    van.add_catalog_item!("rifle-ammo", slot_position: 2)
    van.add_catalog_item!("cutting-torch", slot_position: 3)
    van.add_catalog_item!("keycard-skimmer", slot_position: 4)
    van.add_catalog_item!("deftech-g1-launcher", slot_position: 5)
    van.add_catalog_item!("kinetic-barrier", slot_position: 7)

    vault.add_catalog_item!("assault-suit", slot_position: 0)
    vault.add_catalog_item!("onosen-viii-cyberdeck", slot_position: 2)
    vault.add_catalog_item!("blackout", slot_position: 3)
    vault.add_catalog_item!("neurodampers", slot_position: 4)
    vault.add_catalog_item!("projectile-launch-system", slot_position: 5)
    vault.add_catalog_item!("molly-razors", slot_position: 6)
  end
  private_class_method :populate_party!
end
