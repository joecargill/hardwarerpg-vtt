# Seed a sample Party with Characters, Party Containers, Items, Petty Items, Gold, and Trash.

party = Party.find_or_create_by!(name: "The Iron Lanterns") do |p|
  p.gold = 240
end

if party.characters.empty?
  bram = party.characters.create!(Character.roll_stats.merge(name: "Bram", gold: 35))
  lyra = party.characters.create!(Character.roll_stats.merge(name: "Lyra", gold: 52))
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

  # Torin's Pack (10 slots) + Petty items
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
end
