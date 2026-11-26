# Seed sample Users, Parties, per-Party roles, Characters, Containers, Catalog Items, Gold, and Trash.

seed_password = "Password123!"

def add_catalog_item!(container, key, slot_position: nil, petty: nil, uses: nil)
  entry = CatalogItem.find(key)
  raise ArgumentError, "Unknown catalog item: #{key}" unless entry

  container.add_item!(
    name: entry.name,
    description: entry.description,
    item_category: entry.item_category,
    cyberware_subtypes: entry.cyberware_subtypes,
    die_sides: entry.die_sides,
    dual_wield: entry.dual_wield,
    trigger_die_sides: entry.trigger_die_sides,
    trigger_effect: entry.trigger_effect,
    protection_type: entry.protection_type,
    protection_option: entry.protection_option,
    uses: uses,
    uses_max: entry.uses_max,
    bulky: entry.bulky,
    petty: petty.nil? ? entry.petty : petty,
    slot_position: slot_position,
    tag_names: (petty.nil? ? entry.petty : petty) ? [] : entry.tag_names
  )
end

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
party = Party.find_or_create_by!(name: "The Neon Jackals") do |p|
  p.gold = 2400
end

party.party_memberships.find_or_create_by!(user: gm) { |m| m.role = :game_master }
party.party_memberships.find_or_create_by!(user: alice) { |m| m.role = :player }
party.party_memberships.find_or_create_by!(user: bob) { |m| m.role = :player }

if party.characters.empty?
  heavy = party.characters.create!(
    name: "Tomasz Kowalski",
    gold: 350,
    user: alice,
    body: 15, body_base: 15, body_max: 15,
    agility: 12, agility_base: 12, agility_max: 12,
    control: 7, control_base: 9, control_max: 9,
    stamina: 5, stamina_max: 5
  )

  hacker = party.characters.create!(
    name: "Naomi Sato",
    gold: 520,
    user: bob,
    body: 8, body_base: 8, body_max: 8,
    agility: 11, agility_base: 11, agility_max: 11,
    control: 14, control_base: 16, control_max: 16,
    stamina: 3, stamina_max: 3
  )

  infiltrator = party.characters.create!(
    name: "Elena Vance",
    gold: 180,
    body: 9, body_base: 9, body_max: 9,
    agility: 15, agility_base: 15, agility_max: 15,
    control: 9, control_base: 11, control_max: 11,
    stamina: 4, stamina_max: 4
  )

  # Tank — Installed Cyberware (2 -> Max CTL 7) + Pack
  add_catalog_item!(heavy.installed_cyberware, "subdermal-armor")
  add_catalog_item!(heavy.installed_cyberware, "pain-editor")

  add_catalog_item!(heavy.pack, "onizuka-antibody-combat-shotgun", slot_position: 0)
  add_catalog_item!(heavy.pack, "combat-jacket", slot_position: 2)
  add_catalog_item!(heavy.pack, "riot-shield", slot_position: 3)
  add_catalog_item!(heavy.pack, "combat-knife", slot_position: 4)
  add_catalog_item!(heavy.pack, "shotgun-ammo", slot_position: 5)
  add_catalog_item!(heavy.pack, "shredder-mod", slot_position: 6)
  add_catalog_item!(heavy.pack, "frag-grenade", slot_position: 7)
  add_catalog_item!(heavy.pack, "medkit", slot_position: 8, uses: 2)
  add_catalog_item!(heavy.pack, "lighter")
  add_catalog_item!(heavy.pack, "credchip-empty")

  # Zero — Installed Cyberware (2 -> Max CTL 14) + Pack
  add_catalog_item!(hacker.installed_cyberware, "self-ice")
  add_catalog_item!(hacker.installed_cyberware, "cybereyes")

  add_catalog_item!(hacker.pack, "kuang-mk1-cyberdeck", slot_position: 0)
  add_catalog_item!(hacker.pack, "optic-reset", slot_position: 2)
  add_catalog_item!(hacker.pack, "system-shock", slot_position: 3)
  add_catalog_item!(hacker.pack, "ping", slot_position: 4)
  add_catalog_item!(hacker.pack, "euroarms-directive-pistol", slot_position: 5)
  add_catalog_item!(hacker.pack, "handgun-ammo", slot_position: 6)
  add_catalog_item!(hacker.pack, "electronic-lockpick-kit", slot_position: 7)
  add_catalog_item!(hacker.pack, "helmet", slot_position: 8)
  add_catalog_item!(hacker.pack, "datachip-empty")
  add_catalog_item!(hacker.pack, "credchip-empty")

  # Shade (unassigned) — Installed Cyberware (2 -> Max CTL 9) + Pack
  add_catalog_item!(infiltrator.installed_cyberware, "smartlink")
  add_catalog_item!(infiltrator.installed_cyberware, "reinforced-tendons")

  add_catalog_item!(infiltrator.pack, "deftech-r7-intercess-sniper-rifle", slot_position: 0)
  add_catalog_item!(infiltrator.pack, "aegis-vector-smart-pistol", slot_position: 2)
  add_catalog_item!(infiltrator.pack, "helmet", slot_position: 3)
  add_catalog_item!(infiltrator.pack, "rifle-ammo", slot_position: 4)
  add_catalog_item!(infiltrator.pack, "smart-ammo", slot_position: 5)
  add_catalog_item!(infiltrator.pack, "grappling-hook", slot_position: 6)
  add_catalog_item!(infiltrator.pack, "breathing-mask", slot_position: 7)
  add_catalog_item!(infiltrator.pack, "zip-ties")

  # Party Shared Containers
  motorcycle = party.create_container_from_preset!("motorcycle")
  car        = party.create_container_from_preset!("car")
  van        = party.create_container_from_preset!("van")
  vault      = party.create_container_from_preset!("vault")

  add_catalog_item!(motorcycle, "smoke-grenade", slot_position: 0)
  add_catalog_item!(motorcycle, "paracord", slot_position: 1)

  add_catalog_item!(car, "kevlar-vest", slot_position: 0)
  add_catalog_item!(car, "crowbar", slot_position: 2)
  add_catalog_item!(car, "stimpak", slot_position: 3, uses: 3)
  add_catalog_item!(car, "flashlight", slot_position: 4)

  add_catalog_item!(van, "kuang-x20-assault-rifle", slot_position: 0)
  add_catalog_item!(van, "rifle-ammo", slot_position: 2)
  add_catalog_item!(van, "cutting-torch", slot_position: 3)
  add_catalog_item!(van, "keycard-skimmer", slot_position: 4)
  add_catalog_item!(van, "deftech-g1-launcher", slot_position: 5)
  add_catalog_item!(van, "kinetic-barrier", slot_position: 7)

  add_catalog_item!(vault, "assault-suit", slot_position: 0)
  add_catalog_item!(vault, "onosen-viii-cyberdeck", slot_position: 2)
  add_catalog_item!(vault, "blackout", slot_position: 4)
  add_catalog_item!(vault, "neurodampers", slot_position: 5)
  add_catalog_item!(vault, "projectile-launch-system", slot_position: 6)
  add_catalog_item!(vault, "molly-razors", slot_position: 7)

  # Sample trashed item so Trash restore is immediately visible
  discarded = add_catalog_item!(heavy.pack, "stimpak", slot_position: 9, uses: 0)
  discarded.trash!
else
  party.characters.find_by(name: "Tomasz Kowalski")&.then { |c| c.update!(user: alice) if c.unassigned? }
  party.characters.find_by(name: "Naomi Sato")&.then { |c| c.update!(user: bob) if c.unassigned? }
end

# Party 2: Alice (GM), Sam (Player) — cross-party roles
syndicate = Party.find_or_create_by!(name: "The Chrome Drifters") do |p|
  p.gold = 1200
end

syndicate.party_memberships.find_or_create_by!(user: alice) { |m| m.role = :game_master }
syndicate.party_memberships.find_or_create_by!(user: gm) { |m| m.role = :player }

if syndicate.characters.empty?
  vex = syndicate.characters.create!(
    name: "Marcus Delgado",
    gold: 400,
    user: gm,
    body: 12, body_base: 12, body_max: 12,
    agility: 11, agility_base: 11, agility_max: 11,
    control: 10, control_base: 12, control_max: 12,
    stamina: 4, stamina_max: 4
  )

  add_catalog_item!(vex.installed_cyberware, "adrenal-booster")
  add_catalog_item!(vex.installed_cyberware, "omnihand")

  add_catalog_item!(vex.pack, "kuang-x20-assault-rifle", slot_position: 0)
  add_catalog_item!(vex.pack, "combat-jacket", slot_position: 2)
  add_catalog_item!(vex.pack, "helmet", slot_position: 3)
  add_catalog_item!(vex.pack, "deftech-m9-justice-stun-baton", slot_position: 4)
  add_catalog_item!(vex.pack, "medkit", slot_position: 5, uses: 2)
  add_catalog_item!(vex.pack, "zip-ties")
  add_catalog_item!(vex.pack, "magnesium-strip")

  syndicate_van = syndicate.create_container_from_preset!("van")
  add_catalog_item!(syndicate_van, "mechanical-lockpick-kit", slot_position: 0)
  add_catalog_item!(syndicate_van, "grappling-hook", slot_position: 1)
end

DemoSandbox.reset! if DemoSandbox.enabled?
