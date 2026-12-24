require "application_system_test_case"

class SmokeTest < ApplicationSystemTestCase
  test "sign in and add an item via the modal dialog with catalog autocomplete" do
    sign_in_as(users(:alice))
    visit party_path(parties(:iron_lanterns))

    within("##{dom_id(characters(:bram))}") do
      find("a[aria-label='Add item to slot 1']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_text "New Item"
      fill_in "Name", with: "Medkit"

      within("#catalog_suggestions_listbox") do
        find("button", text: /Medkit/i, match: :first).click
      end

      click_button "Add Item"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    within("##{dom_id(characters(:bram))}") do
      assert_text "Medkit"
    end

    assert containers(:bram_pack).items.active.exists?(name: "Medkit")
  end

  test "tap-to-move swaps two items in a character pack" do
    pack = containers(:bram_pack)
    lantern = pack.add_item!(name: "Lantern", slot_position: 0)
    crowbar = pack.add_item!(name: "Crowbar", slot_position: 1)

    sign_in_as(users(:alice))
    visit character_path(characters(:bram))

    find("button[aria-label='Move Lantern']").click

    within("[data-inventory-move-target='banner']") do
      assert_text "Lantern"
    end

    find("div[data-drop-kind='slot'][data-slot-position='1']").click

    within("div[data-drop-kind='slot'][data-slot-position='1']") do
      assert_text "Lantern"
    end
    within("div[data-drop-kind='slot'][data-slot-position='0']") do
      assert_text "Crowbar"
    end

    assert_equal 1, lantern.reload.slot_position
    assert_equal 0, crowbar.reload.slot_position
  end

  test "character creation form rolls all fields and creates a character" do
    sign_in_as(users(:alice))
    visit new_party_character_path(parties(:iron_lanterns))

    fill_in "Character Name", with: "Kira Vance"
    click_button "Roll All"
    click_button "Create Character"

    assert_text "Kira Vance joined The Iron Lanterns."
    assert_text "Kira Vance"
  end

  test "character form enforces 3..18 bounds on base attributes for create and edit" do
    sign_in_as(users(:alice))
    visit new_party_character_path(parties(:iron_lanterns))

    %w[ body_base agility_base control_base ].each do |attr|
      input = find("input[name='character[#{attr}]']")
      assert_equal "3", input["min"]
      assert_equal "18", input["max"]
    end

    fill_in "Character Name", with: "Boundary Runner"
    fill_in "Base BOD", with: "3"
    fill_in "Base AGL", with: "18"
    fill_in "Base CTL", with: "3"
    fill_in "Max Stamina", with: "4"
    fill_in "Creds", with: "100"
    click_button "Create Character"

    assert_text "Boundary Runner joined The Iron Lanterns."
    character = Character.find_by!(name: "Boundary Runner")

    visit edit_character_path(character)
    %w[ body_base agility_base control_base ].each do |attr|
      input = find("input[name='character[#{attr}]']")
      assert_equal "3", input["min"]
      assert_equal "18", input["max"]
    end

    fill_in "Base BOD", with: "18"
    fill_in "Base CTL", with: "18"
    click_button "Save Changes"

    assert_text "Boundary Runner updated."
    assert_equal 18, character.reload.body_base
    assert_equal 18, character.control_base
  end
end
