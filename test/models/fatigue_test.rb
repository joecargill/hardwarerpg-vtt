require "test_helper"

class FatigueTest < ActiveSupport::TestCase
  setup do
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
    @car = containers(:car)
  end

  test "adding fatigue fills top-down slots, accumulates, and triggers encumbered at 10/10" do
    @bram.pack.add_item!(name: "Crowbar", slot_position: 0, item_category: "gear")
    first = @bram.add_fatigue!
    second = @bram.add_fatigue!

    assert first.fatigue?
    assert_equal "Fatigue", first.display_name
    assert_equal 1, first.slot_position
    assert_equal 2, second.slot_position
    assert_equal 2, @bram.fatigue_count
    assert @bram.has_fatigue?

    7.times { @bram.add_fatigue! }
    assert @bram.inventory_full?
    assert_equal 0, @bram.effective_stamina
    assert_equal "Encumbered", @bram.status_alert

    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.add_fatigue!
    end
  end

  test "fatigue shifts automatically when adding a bulky item requires contiguous space" do
    @bram.pack.add_item!(name: "Lantern", slot_position: 0, item_category: "gear")
    fatigue = @bram.add_fatigue!
    assert_equal 1, fatigue.slot_position

    (3..9).each do |pos|
      @bram.pack.add_item!(name: "Gear #{pos}", slot_position: pos, item_category: "gear")
    end
    @bram.pack.items.where(slot_position: 0).destroy_all

    bulky = @bram.pack.add_item!(name: "Heavy Case", bulky: true, item_category: "gear")
    assert_equal [ 0, 1 ], bulky.occupied_slots
    assert_equal 2, fatigue.reload.slot_position
  end

  test "fatigue cannot be petty, bulky, trashed, moved to other containers, or have traits" do
    fatigue = @bram.add_fatigue!

    assert_raises(ActiveRecord::RecordInvalid) do
      fatigue.move_to!(target_container: @car)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      fatigue.move_to!(target_container: @bram.pack, petty: true)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      fatigue.move_to!(target_container: @lyra.pack)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      fatigue.update_details!(name: "Exhausted")
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      @car.add_fatigue!
    end

    invalid = @bram.pack.items.build(
      party: @party,
      name: "Fatigue",
      slot_position: 5,
      fatigue: true,
      condition_kind: "wound",
      condition_value: 2,
      condition_source: "gunshot"
    )
    assert_not invalid.valid?

    invalid_tags = @bram.pack.items.build(
      party: @party,
      name: "Fatigue",
      slot_position: 5,
      fatigue: true,
      tag_names: %w[ loud ]
    )
    assert_not invalid_tags.valid?

    fatigue.trash!
    assert_not Item.exists?(fatigue.id)
  end

  test "fatigue cannot be manually moved or swapped within its own pack" do
    fatigue = @bram.add_fatigue!
    item = @bram.pack.add_item!(name: "Medkit", slot_position: 4, item_category: "gear")

    assert_raises(ActiveRecord::RecordInvalid) do
      fatigue.move_to!(target_container: @bram.pack, slot_position: 2)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      fatigue.move_to!(target_container: @bram.pack, slot_position: 4)
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      item.move_to!(target_container: @bram.pack, slot_position: fatigue.slot_position)
    end

    assert_equal 0, fatigue.reload.slot_position
    assert_equal 4, item.reload.slot_position
  end

  test "rest! permanently removes all fatigue while preserving wounds, strain, and normal items" do
    gear = @bram.pack.add_item!(name: "Flashlight", slot_position: 0, item_category: "gear")
    wound = @bram.add_condition!(:wound, value: 3, source: "gunshot")
    strain = @bram.add_condition!(:strain, value: 2)
    f1 = @bram.add_fatigue!
    f2 = @bram.add_fatigue!

    cleared = @bram.rest!
    assert_equal 2, cleared
    assert_equal 0, @bram.reload.fatigue_count
    assert_not @bram.has_fatigue?
    assert_not Item.exists?(f1.id)
    assert_not Item.exists?(f2.id)
    assert Item.exists?(gear.id)
    assert Item.exists?(wound.id)
    assert Item.exists?(strain.id)
    assert_equal 0, @party.items.trashed.where(id: [ f1.id, f2.id ]).count
  end
end
