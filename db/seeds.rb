# Seed sample Users, Parties, per-Party roles, Characters, Containers, Catalog Items, Gold, and Trash.

seed_password = "Password123!"

gm = User.find_or_create_by!(email_address: "gm@hardwarerpg.test") do |u|
  u.name = "Sam"
  u.password = seed_password
  u.password_confirmation = seed_password
end
gm.update!(name: "Sam") if gm.name.nil?

alice = User.find_or_create_by!(email_address: "alice@hardwarerpg.test") do |u|
  u.name = "Alice"
  u.password = seed_password
  u.password_confirmation = seed_password
end
alice.update!(name: "Alice") if alice.name.nil?

bob = User.find_or_create_by!(email_address: "bob@hardwarerpg.test") do |u|
  u.password = seed_password
  u.password_confirmation = seed_password
end

# Party 1: Sam (GM), Alice & Bob (Players)
party = Party.find_or_create_by!(name: "The Neon Jackals", demo: false) do |p|
  p.gold = 2400
end

character_details = {
  "Tomasz Kowalski" => {
    custom_traits: [
      "Former Onizuka dockside security with a faded badge tattoo on his forearm.",
      "Cracks his knuckles whenever a negotiation starts going sideways."
    ],
    bonds: [
      { name: "Naomi Sato", description: "Pulled Naomi Sato out of a blown data-vault raid and still watches her back when she jacks in." },
      { name: "Dr. Chen", description: "Owes back-alley ripperdoc Dr. Chen 800 Creds for his Subdermal Armor maintenance." },
      { name: "Elena Vance", description: "Distrusts Elena Vance's quiet exits, though she has never left him pinned down." }
    ]
  },
  "Naomi Sato" => {
    custom_traits: [
      "Taps packet-timing rhythms against her Cyberdeck casing when thinking.",
      "Keeps her late sister's encrypted data-locket tucked inside her collar."
    ],
    bonds: [
      { name: "Kuang Security Chief", description: "Hunting the Kuang Systems security chief who burned her sister's neural rig." },
      { name: "Tomasz Kowalski", description: "Trusts Tomasz Kowalski to hold a doorway long enough for her to pull the payload." },
      { name: "Vesper", description: "Trades black-market ICE breakers with an anonymous broker known only as Vesper." }
    ]
  },
  "Elena Vance" => {
    custom_traits: [
      "Counts exits and rooftop sightlines before sitting down in any room.",
      "Carries a fresh gunshot scar from a botched extraction in Sector 4."
    ],
    bonds: [
      { name: "DefTech Handler", description: "Hiding a corporate extraction dossier that could sink her former DefTech handler." },
      { name: "Naomi Sato", description: "Uses Naomi Sato's scrubbed identities to stay off orbital transit watchlists." },
      { name: "Fixer Rook", description: "Owes Fixer Rook one unasked-for favor for the safe house in the lower sprawl." }
    ]
  },
  "Marcus Delgado" => {
    custom_traits: [
      "Keeps his Omnihand spotless while the rest of his gear stays battle-worn.",
      "Refuses to sleep with his back to a door since the Orbital Dock 9 lockout."
    ],
    bonds: [
      { name: "Dock 9 Lieutenant", description: "Swore to track down the syndicate lieutenant who stranded his old crew on Dock 9." },
      { name: "Younger Brother", description: "Sends a cut of every haul to his younger brother's clinic in the industrial ring." }
    ]
  }
}

backfill_character_details = ->(character) do
  details = character_details.fetch(character.name)

  if character.character_traits.empty?
    details[:custom_traits].each_with_index do |value, position|
      character.character_traits.create!(value: value, position: position)
    end
  end

  if character.character_bonds.empty?
    details[:bonds].each_with_index do |bond, position|
      character.character_bonds.create!(name: bond[:name], description: bond[:description], position: position)
    end
  end
end

party.party_memberships.find_or_create_by!(user: gm) { |m| m.role = :game_master }
party.party_memberships.find_or_create_by!(user: alice) { |m| m.role = :player }
party.party_memberships.find_or_create_by!(user: bob) { |m| m.role = :player }

if party.characters.empty?
  heavy = party.characters.create!(
    name: "Tomasz Kowalski",
    background: "nomad",
    gold: 350,
    user: alice,
    body: 15, body_base: 15, body_max: 15,
    agility: 12, agility_base: 12, agility_max: 12,
    control: 7, control_base: 9, control_max: 9,
    stamina: 5, stamina_max: 5,
    age: 34,
    physique: "Brawny", skin: "Scarred", hair: "Bald", face: "Square",
    speech: "Booming", clothing: "Frayed", virtue: "Courageous", vice: "Aggressive"
  )

  hacker = party.characters.create!(
    name: "Naomi Sato",
    background: "street_kid",
    gold: 520,
    user: bob,
    body: 8, body_base: 8, body_max: 8,
    agility: 11, agility_base: 11, agility_max: 11,
    control: 14, control_base: 16, control_max: 16,
    stamina: 3, stamina_max: 3,
    age: 25,
    physique: "Lanky", skin: "Tattooed", hair: "Braided", face: "Sharp",
    speech: "Precise", clothing: "Antique", virtue: "Serene", vice: "Vengeful"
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
    speech: "Whispery", clothing: "Elegant", virtue: "Cautious", vice: "Deceitful"
  )

  # Tomasz Kowalski — Installed Cyberware (2 -> Max CTL 7) + Pack
  heavy.installed_cyberware.add_catalog_item!("subdermal-armor")
  heavy.installed_cyberware.add_catalog_item!("pain-editor")
  heavy.installed_cyberware.items.reset
  backfill_character_details.call(heavy)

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

  # Naomi Sato — Installed Cyberware (2 -> Max CTL 14) + Pack
  hacker.installed_cyberware.add_catalog_item!("self-ice")
  hacker.installed_cyberware.add_catalog_item!("cybereyes")
  hacker.installed_cyberware.items.reset
  backfill_character_details.call(hacker)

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

  # Elena Vance (unassigned) — Installed Cyberware (2 -> Max CTL 9) + Pack
  infiltrator.installed_cyberware.add_catalog_item!("smartlink")
  infiltrator.installed_cyberware.add_catalog_item!("reinforced-tendons")
  infiltrator.installed_cyberware.items.reset
  backfill_character_details.call(infiltrator)

  infiltrator.pack.add_catalog_item!("deftech-r7-intercess-sniper-rifle", slot_position: 0)
  infiltrator.pack.add_catalog_item!("aegis-vector-smart-pistol", slot_position: 2)
  infiltrator.pack.add_catalog_item!("helmet", slot_position: 3, equipped: true)
  infiltrator.pack.add_catalog_item!("rifle-ammo", slot_position: 4)
  infiltrator.pack.add_catalog_item!("handgun-ammo", slot_position: 5)
  infiltrator.pack.add_catalog_item!("grappling-hook", slot_position: 6)
  infiltrator.pack.add_catalog_item!("breathing-mask", slot_position: 7)
  infiltrator.pack.add_catalog_item!("zip-ties")
  infiltrator.add_condition!(:wound, value: 2, source: "gunshot")

  # Party Shared Containers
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

  # Sample trashed item so Trash restore is immediately visible
  discarded = heavy.pack.add_catalog_item!("stimpak", slot_position: 9, uses: 0)
  discarded.trash!
else
  party.characters.find_by(name: "Tomasz Kowalski")&.then do |c|
    c.update!(user: alice) if c.unassigned?
    if c.pack.items.active.with_protection.where(equipped: true).none?
      c.pack.items.active.where(name: [ "Combat Jacket", "Riot Shield" ]).find_each { |item| item.set_equipped!(true) }
    end
    backfill_character_details.call(c)
  end

  party.characters.find_by(name: "Naomi Sato")&.then do |c|
    c.update!(user: bob) if c.unassigned?
    if c.pack.items.active.with_protection.where(equipped: true).none?
      c.pack.items.active.where(name: [ "Kuang MK.1 Cyberdeck", "Helmet" ]).find_each { |item| item.set_equipped!(true) }
    end
    backfill_character_details.call(c)
  end

  party.characters.find_by(name: "Elena Vance")&.then do |c|
    if c.pack.items.active.with_protection.where(equipped: true).none?
      c.pack.items.active.where(name: "Helmet").find_each { |item| item.set_equipped!(true) }
    end
    backfill_character_details.call(c)
  end
end

# Party 2: Alice (GM), Sam (Player) — cross-party roles
syndicate = Party.find_or_create_by!(name: "The Chrome Drifters", demo: false) do |p|
  p.gold = 1200
end

syndicate.party_memberships.find_or_create_by!(user: alice) { |m| m.role = :game_master }
syndicate.party_memberships.find_or_create_by!(user: gm) { |m| m.role = :player }

if syndicate.characters.empty?
  delgado = syndicate.characters.create!(
    name: "Marcus Delgado",
    background: "nomad",
    gold: 400,
    user: gm,
    body: 12, body_base: 12, body_max: 12,
    agility: 11, agility_base: 11, agility_max: 11,
    control: 10, control_base: 12, control_max: 12,
    stamina: 4, stamina_max: 4,
    age: 38,
    physique: "Rugged", skin: "Weathered", hair: "Wavy", face: "Bony",
    speech: "Blunt", clothing: "Bloody", virtue: "Disciplined", vice: "Bitter"
  )

  delgado.installed_cyberware.add_catalog_item!("adrenal-booster")
  delgado.installed_cyberware.add_catalog_item!("omnihand")
  delgado.installed_cyberware.items.reset
  backfill_character_details.call(delgado)

  delgado.pack.add_catalog_item!("kuang-x20-assault-rifle", slot_position: 0)
  delgado.pack.add_catalog_item!("combat-jacket", slot_position: 2, equipped: true)
  delgado.pack.add_catalog_item!("helmet", slot_position: 3, equipped: true)
  delgado.pack.add_catalog_item!("deftech-m9-justice-stun-baton", slot_position: 4)
  delgado.pack.add_catalog_item!("medkit", slot_position: 5, uses: 2)
  delgado.pack.add_catalog_item!("zip-ties")
  delgado.pack.add_catalog_item!("magnesium-strips", uses: 3)
  delgado.add_condition!(:strain, value: 3)

  syndicate_van = syndicate.create_container_from_preset!("van")
  syndicate_van.add_catalog_item!("mechanical-lockpick-kit", slot_position: 0)
  syndicate_van.add_catalog_item!("grappling-hook", slot_position: 1)
else
  syndicate.characters.find_by(name: "Marcus Delgado")&.then do |c|
    backfill_character_details.call(c)
  end
end

DemoSandbox.reset! if DemoSandbox.enabled?
