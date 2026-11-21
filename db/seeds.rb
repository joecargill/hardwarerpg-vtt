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

  # Bram's Pack (10 slots) + Petty items
  bram.pack.add_item!(name: "Longsword (d8)", slot_position: 0)
  bram.pack.add_item!(name: "Chainmail (2 Armor)", slot_position: 2, bulky: true)
  bram.pack.add_item!(name: "Torch (3 uses)", slot_position: 4)
  bram.pack.add_item!(name: "Rations (3 days)", slot_position: 5)
  bram.pack.add_item!(name: "Iron Spikes (6)", slot_position: 6)
  bram.pack.add_item!(name: "Flint & Steel", petty: true)
  bram.pack.add_item!(name: "Lucky Brass Coin", petty: true)

  # Lyra's Pack (10 slots) + Petty items
  lyra.pack.add_item!(name: "Shortbow (d6)", slot_position: 0)
  lyra.pack.add_item!(name: "Quiver of Arrows", slot_position: 1)
  lyra.pack.add_item!(name: "Lantern & Oil", slot_position: 2)
  lyra.pack.add_item!(name: "Lockpicks", slot_position: 3)
  lyra.pack.add_item!(name: "Chalk Stub", petty: true)
  lyra.pack.add_item!(name: "Silver Signet Ring", petty: true)

  # Torin's Pack (10 slots, unassigned for adoption) + Petty items
  torin.pack.add_item!(name: "Warhammer (d8)", slot_position: 0)
  torin.pack.add_item!(name: "Shield (+1 Armor)", slot_position: 1)
  torin.pack.add_item!(name: "Spellbook: Ward", slot_position: 2)
  torin.pack.add_item!(name: "Rope (50 ft)", slot_position: 3)
  torin.pack.add_item!(name: "Waterskin", slot_position: 4)
  torin.pack.add_item!(name: "Charcoal Pencil", petty: true)

  # Party Shared Containers
  wagon = party.create_container_from_preset!("wagon")
  mule  = party.create_container_from_preset!("mule")
  vault = party.create_container_from_preset!("vault")

  wagon.add_item!(name: "Camping Tent", slot_position: 0)
  wagon.add_item!(name: "Barrel of Salted Pork", slot_position: 2, bulky: true)
  wagon.add_item!(name: "Spare Wheel", slot_position: 4)

  mule.add_item!(name: "Saddlebags of Rations", slot_position: 0)
  mule.add_item!(name: "Crowbar", slot_position: 1)

  vault.add_item!(name: "Ancient Tapestry", slot_position: 0)
  vault.add_item!(name: "Silver Candelabra", slot_position: 1)
  vault.add_item!(name: "Deed to Watchtower", slot_position: 2)

  # Sample trashed item so Trash restore is immediately visible
  discarded = bram.pack.add_item!(name: "Cracked Vial", slot_position: 9)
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
  vex.pack.add_item!(name: "Hand Crossbow", slot_position: 0)
  vex.pack.add_item!(name: "Grappling Hook", slot_position: 1)
  vex.pack.add_item!(name: "Skeleton Key", petty: true)

  syndicate.create_container_from_preset!("mule")
end
