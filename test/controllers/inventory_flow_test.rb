require "test_helper"

class InventoryFlowTest < ActionDispatch::IntegrationTest
  setup do
    @party = Party.create!(name: "The Iron Lanterns", gold: 100)
    @bram = @party.characters.create!(name: "Bram", gold: 20)
    @wagon = @party.create_container_from_preset!("wagon")
  end

  test "viewing party inventory shows characters, containers, gold, and trash" do
    get party_path(@party)
    assert_response :success
    assert_select "h1", "The Iron Lanterns"
    assert_select "h3", "Bram"
    assert_select "h3", "Wagon"
  end

  test "adding an item to an empty slot via POST" do
    assert_difference -> { @bram.pack.items.active.count }, 1 do
      post container_items_path(@bram.pack), params: {
        item: { name: "Dagger", slot_position: 2, petty: false }
      }
    end
    assert_redirected_to party_path(@party)
    assert_equal "Dagger", @bram.pack.item_at(2).name
  end

  test "moving an item via JSON PATCH (drag and drop)" do
    item = @bram.pack.add_item!(name: "Shield", slot_position: 0)

    patch item_move_path(item),
          params: { container_id: @wagon.id, slot_position: 3, petty: false },
          as: :json

    assert_response :ok
    assert_equal @wagon, item.reload.container
    assert_equal 3, item.slot_position
  end

  test "trashing and restoring an item via RESTful trashing resource" do
    item = @bram.pack.add_item!(name: "Torch", slot_position: 1)

    post item_trashing_path(item), as: :json
    assert_response :ok
    assert item.reload.trashed?

    delete item_trashing_path(item)
    assert_redirected_to party_path(@party)
    assert item.reload.active?
  end

  test "updating character and party gold" do
    patch character_gold_path(@bram), params: { delta: 5 }
    assert_equal 25, @bram.reload.gold

    patch party_gold_path(@party), params: { gold: 350 }
    assert_equal 350, @party.reload.gold
  end

  test "creating party container from preset and custom" do
    assert_difference -> { @party.containers.count }, 2 do
      post party_containers_path(@party), params: { preset: "vault" }
      post party_containers_path(@party), params: { container: { name: "Rowboat", capacity: 12 } }
    end

    assert_equal 30, @party.containers.find_by!(name: "Vault").capacity
    assert_equal 12, @party.containers.find_by!(name: "Rowboat").capacity
  end

  test "editing an item name and bulky status via PATCH" do
    item = @bram.pack.add_item!(name: "Spear", slot_position: 9)

    patch item_path(item), params: { item: { name: "Pike", bulky: "1" } }
    assert_redirected_to party_path(@party)

    item.reload
    assert_equal "Pike", item.name
    assert item.bulky?
    assert_equal 8, item.slot_position
  end
end
