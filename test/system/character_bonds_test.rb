require "application_system_test_case"

class CharacterBondsTest < ApplicationSystemTestCase
  test "adding, removing, and preserving bonds across creation, validation errors, and editing" do
    sign_in_as(users(:alice))
    visit new_party_character_path(parties(:iron_lanterns))

    fill_in "Character Name", with: "Kira Vance"
    click_button "Roll All"

    within("[aria-label='Bonds']") do
      click_button "Add Bond"
      bond_inputs = all("[data-nested-fields-target='container'] input[type='text']")
      bond_inputs[0].fill_in with: "Owes Fixer Rook."

      click_button "Add Bond"
      bond_inputs = all("[data-nested-fields-target='container'] input[type='text']")
      bond_inputs[1].fill_in with: "Temporary bond to discard"

      click_button "Add Bond"
      bond_inputs = all("[data-nested-fields-target='container'] input[type='text']")
      bond_inputs[2].fill_in with: "   "

      # Remove the second (unsaved) bond row before submitting
      all("[data-nested-fields-target='row'] button[aria-label='Remove bond']")[1].click
      assert_selector "[data-nested-fields-target='container'] [data-nested-fields-target='row']", count: 2
    end

    click_button "Create Character"

    assert_text "Kira Vance joined The Iron Lanterns."
    kira = parties(:iron_lanterns).characters.find_by!(name: "Kira Vance")
    within("#bonds_character_#{kira.id}") do
      assert_text "Owes Fixer Rook."
      assert_no_text "Temporary bond to discard"
    end
    assert_equal [ "Owes Fixer Rook." ], kira.bond_list_items

    # Edit: add a new bond, remove existing bond, trigger validation error, then fix and save
    visit edit_character_path(kira)
    within("[aria-label='Bonds']") do
      click_button "Add Bond"
      all("[data-nested-fields-target='container'] input[type='text']").last.fill_in with: "Sworn to protect Bram."
      first("[data-nested-fields-target='row'] button[aria-label='Remove bond']").click
    end

    fill_in "Character Name", with: "   "
    click_button "Save Changes"

    assert_text "Name can't be blank"
    # Removed persisted row stays hidden; new unsaved bond is preserved
    within("[aria-label='Bonds']") do
      assert_selector "[data-nested-fields-target='container'] [data-nested-fields-target='row']:not(.hidden)", count: 1
      assert_equal "Sworn to protect Bram.", find("[data-nested-fields-target='container'] [data-nested-fields-target='row']:not(.hidden) input[type='text']").value
    end

    fill_in "Character Name", with: "Kira Vance"
    click_button "Save Changes"

    assert_text "Kira Vance updated."
    within("#bonds_character_#{kira.id}") do
      assert_text "Sworn to protect Bram."
      assert_no_text "Owes Fixer Rook."
    end

    # Remove final bond and verify empty state
    visit edit_character_path(kira)
    within("[aria-label='Bonds']") do
      first("[data-nested-fields-target='row'] button[aria-label='Remove bond']").click
    end
    click_button "Save Changes"

    within("#bonds_character_#{kira.id}") do
      assert_text "No bonds set."
    end
  end
end
