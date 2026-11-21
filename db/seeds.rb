# Seed sample Users, Parties, per-Party roles, Characters, Containers, Items, Gold, and Trash.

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

# Party 1: gm is Game Master; alice and bob are Players
party = Party.find_or_create_by!(name: "The Iron Lanterns") do |p|
  p.gold = 240
end

party.party_memberships.find_or_create_by!(user: gm) { |m| m.role = :game_master }
party.party_memberships.find_or_create_by!(user: alice) { |m| m.role = :player }
party.party_memberships.find_or_create_by!(user: bob) { |m| m.role = :player }

if party.characters.empty?
  bram = party.characters.create!(Character.roll_stats.merge(name: "Bram", gold: 35, user: alice))
  lyra = party.characters.create!(Character.roll_stats.merge(name: "Lyra", gold: 52, user: bob))
  torin = party.characters.create!(Character.roll_stats.merge(name: "Torin", gold: 18))

  # Bram's Pack (10 slots) + Petty items (Armor: 2)
  bram.pack.add_item!(
    name: "Longsword",
    slot_position: 0,
    item_category: "weapon",
    die_sides: 8,
    description: "Well-balanced double-edged blade forged in the Iron Marches."
  )
  bram.pack.add_item!(
    name: "Chainmail",
    slot_position: 2,
    bulky: true,
    item_category: "armor",
    armor_option: "2",
    description: "Heavy riveted steel links protecting torso and shoulders."
  )
  bram.pack.add_item!(
    name: "Torch",
    slot_position: 4,
    item_category: "consumable",
    uses: 2,
    uses_max: 3,
    description: "Pitch-soaked pine brand; illuminates a room for one dungeon turn per use."
  )
  bram.pack.add_item!(
    name: "Rations",
    slot_position: 5,
    item_category: "consumable",
    uses: 3,
    uses_max: 3,
    description: "Dried venison, hardtack, and salted nuts."
  )
  bram.pack.add_item!(
    name: "Iron Spikes",
    slot_position: 6,
    item_category: "consumable",
    uses: 6,
    uses_max: 6,
    description: "Heavy forged wedges for jamming doors or anchoring climbing lines."
  )
  bram.pack.add_item!(
    name: "Flint & Steel",
    petty: true,
    item_category: "gear",
    description: "Pocket striker tucked inside a waxed leather pouch."
  )
  bram.pack.add_item!(
    name: "Lucky Brass Coin",
    petty: true,
    item_category: "gear",
    description: "Worn double-headed coin kept for quiet wagers."
  )

  # Lyra's Pack (10 slots) + Petty items (Armor: 1)
  lyra.pack.add_item!(
    name: "Shortbow",
    slot_position: 0,
    item_category: "weapon",
    die_sides: 6,
    tag_names: [ "precise" ],
    description: "Recurve yew bow strung with waxed sinew."
  )
  lyra.pack.add_item!(
    name: "Brigandine",
    slot_position: 1,
    item_category: "armor",
    armor_option: "1",
    description: "Boiled leather jerkin reinforced with riveted iron plates."
  )
  lyra.pack.add_item!(
    name: "Quiver of Arrows",
    slot_position: 2,
    item_category: "consumable",
    uses: 12,
    uses_max: 12,
    description: "Bodkin-tipped fletched arrows in a weatherproof tube."
  )
  lyra.pack.add_item!(
    name: "Lantern & Oil",
    slot_position: 3,
    item_category: "consumable",
    uses: 4,
    uses_max: 4,
    description: "Shuttered brass storm lantern with four flasks of lamp oil."
  )
  lyra.pack.add_item!(
    name: "Lockpicks",
    slot_position: 4,
    item_category: "gear",
    description: "Roll of tempered tension wrenches and fine rakes."
  )
  lyra.pack.add_item!(
    name: "Chalk Stub",
    petty: true,
    item_category: "gear",
    description: "Marks cleared passages and hidden triggers."
  )
  lyra.pack.add_item!(
    name: "Silver Signet Ring",
    petty: true,
    item_category: "gear",
    description: "Engraved with a faded crest of the Lantern Guild."
  )

  # Torin's Pack (10 slots, unassigned for adoption) + Petty items (Armor: 1)
  torin.pack.add_item!(
    name: "Warhammer",
    slot_position: 0,
    bulky: true,
    item_category: "weapon",
    die_sides: 10,
    tag_names: [ "slow" ],
    description: "Two-handed steel maul meant to crush plate and bone alike."
  )
  torin.pack.add_item!(
    name: "Shield",
    slot_position: 2,
    item_category: "armor",
    armor_option: "+1",
    description: "Iron-rimmed oak buckler; splinter it to absorb a critical blow."
  )
  torin.pack.add_item!(
    name: "Spellbook: Ward",
    slot_position: 3,
    item_category: "gear",
    description: "Summons a shimmering silver circle that bars hostile passage until broken."
  )
  torin.pack.add_item!(
    name: "Rope",
    slot_position: 4,
    item_category: "gear",
    description: "50 ft of braided hemp climbing rope."
  )
  torin.pack.add_item!(
    name: "Waterskin",
    slot_position: 5,
    item_category: "consumable",
    uses: 3,
    uses_max: 3,
    description: "Oiled goatskin flask filled with spring water."
  )
  torin.pack.add_item!(
    name: "Charcoal Pencil",
    petty: true,
    item_category: "gear",
    description: "Used for sketching dungeon maps and hasty notes."
  )

  # Party Shared Containers
  wagon = party.create_container_from_preset!("wagon")
  mule  = party.create_container_from_preset!("mule")
  vault = party.create_container_from_preset!("vault")

  wagon.add_item!(
    name: "Camping Tent",
    slot_position: 0,
    item_category: "gear",
    description: "Canvas A-frame shelter sized for four travelers."
  )
  wagon.add_item!(
    name: "Firebomb",
    slot_position: 1,
    item_category: "weapon",
    die_sides: 10,
    tag_names: [ "blast" ],
    description: "Ceramic flask of alchemical oil that ignites an area on impact."
  )
  wagon.add_item!(
    name: "Barrel of Salted Pork",
    slot_position: 2,
    bulky: true,
    item_category: "consumable",
    uses: 6,
    uses_max: 6,
    description: "Oak cask of cured provisions enough to resupply the party."
  )
  wagon.add_item!(
    name: "Spare Wheel",
    slot_position: 4,
    item_category: "gear",
    description: "Iron-bound spoked wagon wheel strapped to the side rail."
  )

  mule.add_item!(
    name: "Saddlebags of Rations",
    slot_position: 0,
    item_category: "consumable",
    uses: 6,
    uses_max: 6,
    description: "Twin canvas panniers packed with dry travel food."
  )
  mule.add_item!(
    name: "Crowbar",
    slot_position: 1,
    item_category: "gear",
    description: "Forged iron prybar for forcing stuck chests and stone slabs."
  )
  mule.add_item!(
    name: "Helmet",
    slot_position: 2,
    item_category: "armor",
    armor_option: "+1",
    description: "Fluted steel kettle helm fitted with a padded liner."
  )

  vault.add_item!(
    name: "Ancient Tapestry",
    slot_position: 0,
    bulky: true,
    item_category: "gear",
    description: "Woven silk banner recovered from the sunken keep."
  )
  vault.add_item!(
    name: "Silver Candelabra",
    slot_position: 2,
    item_category: "gear",
    description: "Five-branched heirloom candlestick worth 120 GP to a collector."
  )
  vault.add_item!(
    name: "Deed to Watchtower",
    slot_position: 3,
    item_category: "gear",
    description: "Wax-sealed parchment granting stewardship of Greystone Watch."
  )
  vault.add_item!(
    name: "Repeating Crossbow",
    slot_position: 4,
    item_category: "weapon",
    die_sides: 6,
    tag_names: [ "autofire" ],
    description: "Clockwork-fed arbalest mounted with a six-bolt magazine."
  )

  # Sample trashed item so Trash restore is immediately visible
  discarded = bram.pack.add_item!(
    name: "Cracked Vial",
    slot_position: 9,
    item_category: "consumable",
    uses: 0,
    uses_max: 1,
    description: "Empty glass phial stained with dried healing salve."
  )
  discarded.trash!
else
  party.characters.find_by(name: "Bram")&.then { |c| c.update!(user: alice) if c.unassigned? }
  party.characters.find_by(name: "Lyra")&.then { |c| c.update!(user: bob) if c.unassigned? }
end

# Party 2: alice is Game Master; gm is Player (demonstrating cross-party roles)
syndicate = Party.find_or_create_by!(name: "The Rust Syndicate") do |p|
  p.gold = 120
end

syndicate.party_memberships.find_or_create_by!(user: alice) { |m| m.role = :game_master }
syndicate.party_memberships.find_or_create_by!(user: gm) { |m| m.role = :player }

if syndicate.characters.empty?
  vex = syndicate.characters.create!(Character.roll_stats.merge(name: "Vex", gold: 40, user: gm))
  vex.pack.add_item!(
    name: "Hand Crossbow",
    slot_position: 0,
    item_category: "weapon",
    die_sides: 6,
    tag_names: [ "autofire" ],
    description: "Compact brass-framed repeating pistol-crossbow."
  )
  vex.pack.add_item!(
    name: "Frag Grenade",
    slot_position: 1,
    item_category: "weapon",
    die_sides: 10,
    tag_names: [ "blast" ],
    description: "Packed shrapnel charge; deals blast damage to all targets in range."
  )
  vex.pack.add_item!(
    name: "Scrap Plate",
    slot_position: 2,
    item_category: "armor",
    armor_option: "1",
    description: "Riveted salvage pauldrons strapped over a heavy coat."
  )
  vex.pack.add_item!(
    name: "Medkit",
    slot_position: 3,
    item_category: "consumable",
    uses: 2,
    uses_max: 2,
    description: "Field bandages, antiseptic spirits, and bone-knit splints."
  )
  vex.pack.add_item!(
    name: "Grappling Hook",
    slot_position: 4,
    item_category: "gear",
    description: "Folding three-pronged steel hook with 30 ft of cord."
  )
  vex.pack.add_item!(
    name: "Warding Charm",
    petty: true,
    item_category: "armor",
    armor_option: "+1",
    description: "Runed brass talisman that deflects stray blows."
  )
  vex.pack.add_item!(
    name: "Skeleton Key",
    petty: true,
    item_category: "gear",
    description: "Master-filed warded key that opens common iron tumblers."
  )

  syndicate_mule = syndicate.create_container_from_preset!("mule")
  syndicate_mule.add_item!(
    name: "Flare Pack",
    slot_position: 0,
    item_category: "consumable",
    uses: 3,
    uses_max: 3,
    description: "Three phosphorus signal sticks that burn bright crimson."
  )
end
