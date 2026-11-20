require "test_helper"

class InventoryTest < ActiveSupport::TestCase
  setup do
    @party = Party.create!(name: "Test Party", gold: 100)
    @bram = @party.characters.create!(name: "Bram", gold: 25)
    @lyra = @party.characters.create!(name: "Lyra", gold: 10)
    @wagon = @party.create_container_from_preset!("wagon")
    @vault = @party.create_container_from_preset!("vault")
    @mule = @party.create_container_from_preset!("mule")
  end

  test "character automatically gets a 10-slot pack" do
    assert_not_nil @bram.pack
    assert_equal 10, @bram.capacity
    assert_equal 10, @bram.slots.size
    assert @bram.pack.character_pack?
  end

  test "party container presets have expected capacities" do
    assert_equal 6, @wagon.capacity
    assert_equal 30, @vault.capacity
    assert_equal 4, @mule.capacity
    assert @wagon.party_storage?
  end

  test "adding slotted and petty items" do
    sword = @bram.pack.add_item!(name: "Sword", slot_position: 0)
    coin = @bram.pack.add_item!(name: "Lucky Coin", petty: true)

    assert_equal 0, sword.slot_position
    assert_not sword.petty?
    assert_nil coin.slot_position
    assert coin.petty?
    assert_equal 1, @bram.occupied_slot_count
    assert_equal [ coin ], @bram.petty_items.to_a
  end

  test "petty items cannot be added to party storage containers" do
    assert_raises(ActiveRecord::RecordInvalid) do
      @wagon.add_item!(name: "Chalk", petty: true)
    end
  end

  test "moving item within a container and between containers" do
    torch = @bram.pack.add_item!(name: "Torch", slot_position: 0)

    torch.move_to!(target_container: @bram.pack, slot_position: 4)
    assert_equal 4, torch.reload.slot_position

    torch.move_to!(target_container: @wagon, slot_position: 2)
    assert_equal @wagon, torch.reload.container
    assert_equal 2, torch.slot_position

    torch.move_to!(target_container: @lyra.pack, slot_position: 1)
    assert_equal @lyra.pack, torch.reload.container
    assert_equal 1, torch.slot_position
  end

  test "moving item onto an occupied slot swaps the two items atomically" do
    sword = @bram.pack.add_item!(name: "Sword", slot_position: 0)
    bow = @lyra.pack.add_item!(name: "Bow", slot_position: 3)

    sword.move_to!(target_container: @lyra.pack, slot_position: 3)

    assert_equal @lyra.pack, sword.reload.container
    assert_equal 3, sword.slot_position

    assert_equal @bram.pack, bow.reload.container
    assert_equal 0, bow.slot_position
  end

  test "moving slotted item to character petty zone clears slot_position" do
    chalk = @bram.pack.add_item!(name: "Chalk", slot_position: 2)

    chalk.move_to!(target_container: @lyra.pack, petty: true)

    assert_equal @lyra.pack, chalk.reload.container
    assert chalk.petty?
    assert_nil chalk.slot_position
    assert_equal 0, @bram.occupied_slot_count
  end

  test "trashing and restoring items" do
    lantern = @bram.pack.add_item!(name: "Lantern", slot_position: 1)
    lantern.trash!

    assert lantern.reload.trashed?
    assert_nil lantern.slot_position
    assert_equal 0, @bram.occupied_slot_count
    assert_includes @party.trashed_items, lantern

    lantern.restore!
    assert lantern.reload.active?
    assert_equal @bram.pack, lantern.container
    assert_equal 0, lantern.slot_position
  end

  test "restoring item falls back to another party container when original container is full" do
    rope = @mule.add_item!(name: "Rope", slot_position: 0)
    rope.trash!

    # Fill all 4 slots of the mule
    4.times { |i| @mule.add_item!(name: "Crate #{i}", slot_position: i) }
    assert @mule.full?

    rope.restore!
    assert rope.reload.active?
    assert_not_equal @mule, rope.container
    assert_not_nil rope.slot_position
  end

  test "dragging trashed item directly onto an empty slot restores it there" do
    vial = @bram.pack.add_item!(name: "Vial", slot_position: 0)
    vial.trash!

    vial.move_to!(target_container: @vault, slot_position: 15)
    assert vial.reload.active?
    assert_equal @vault, vial.container
    assert_equal 15, vial.slot_position
  end

  test "gold tracking clamps at zero and does not consume slots" do
    @bram.adjust_gold!(-50)
    assert_equal 0, @bram.reload.gold

    @party.set_gold!(500)
    assert_equal 500, @party.reload.gold
    assert_equal 0, @bram.occupied_slot_count
  end
end
