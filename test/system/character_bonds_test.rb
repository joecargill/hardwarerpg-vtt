require "application_system_test_case"

class CharacterBondsTest < ApplicationSystemTestCase
  test "adding, removing, and preserving bonds with name, optional description, and compact modal steppers" do
    sign_in_as(users(:alice))
    visit new_party_character_path(parties(:iron_lanterns))

    fill_in "Character Name", with: "Kira Vance"
    click_button "Roll All"

    within("[aria-label='Bonds']") do
      click_button "Add Bond"
      name_inputs = all("[data-nested-fields-target='container'] input[aria-label='Bond name']")
      desc_inputs = all("[data-nested-fields-target='container'] textarea[aria-label='Bond description']")
      name_inputs[0].fill_in with: "Fixer Rook"
      desc_inputs[0].fill_in with: "Owes Fixer Rook"

      click_button "Add Bond"
      name_inputs = all("[data-nested-fields-target='container'] input[aria-label='Bond name']")
      desc_inputs = all("[data-nested-fields-target='container'] textarea[aria-label='Bond description']")
      name_inputs[1].fill_in with: "Temporary Bond"
      desc_inputs[1].fill_in with: "Temporary bond to discard"

      click_button "Add Bond"
      name_inputs = all("[data-nested-fields-target='container'] input[aria-label='Bond name']")
      name_inputs[2].fill_in with: "   "

      # Remove the second (unsaved) bond row before submitting
      all("[data-nested-fields-target='row'] button[aria-label='Remove bond']")[1].click
      assert_selector "[data-nested-fields-target='container'] [data-nested-fields-target='row']", count: 2
    end

    click_button "Create Character"

    assert_text "Kira Vance joined The Iron Lanterns."
    kira = parties(:iron_lanterns).characters.find_by!(name: "Kira Vance")
    expected_ctl = kira.max_stat("control")
    bond = kira.character_bonds.first!

    within("#bonds_character_#{kira.id}") do
      assert_no_text "Temporary bond to discard"
      assert_no_selector "[data-bond-max]"
      assert_no_selector "ul button"
      within("#character_bond_#{bond.id}") do
        assert_selector "[data-bond-name]", text: "Fixer Rook"
        assert_selector "[data-bond-description]", text: "Owes Fixer Rook."
        assert_selector "[data-bond-current]", text: expected_ctl.to_s
      end

      find("#character_bond_#{bond.id} a").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_selector ".modal-dialog.modal-dialog-auto"
      assert_selector "h2", text: "Fixer Rook"
      assert_selector "[data-bond-description]", text: "Owes Fixer Rook."
      assert_selector "[data-bond-current]", text: expected_ctl.to_s
      assert_selector "[data-bond-max]", text: /\AMax #{expected_ctl}\z/i
      assert_selector "button[aria-label='Increase value for Fixer Rook'][disabled]"

      find("button[aria-label='Decrease value for Fixer Rook']").click
      assert_selector "[data-bond-current]", text: (expected_ctl - 1).to_s
      assert_selector "button[aria-label='Increase value for Fixer Rook']:not([disabled])"

      find("button[aria-label='Increase value for Fixer Rook']").click
      assert_selector "[data-bond-current]", text: expected_ctl.to_s
      assert_selector "button[aria-label='Increase value for Fixer Rook'][disabled]"

      find("button[aria-label='Close']").click
    end
    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal [ "Fixer Rook" ], kira.bond_list_items

    # Edit via the Bonds section modal: add a new bond (without description), remove existing bond, trigger validation error, then fix and save
    visit character_path(kira)
    within("#bonds_character_#{kira.id}") do
      click_link "Edit Bonds"
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_text "Edit Bonds"
      click_button "Add Bond"
      all("[data-nested-fields-target='container'] input[aria-label='Bond name']").last.fill_in with: "Bram"
      first("[data-nested-fields-target='row'] button[aria-label='Remove bond']").click

      # Trigger validation error (> 300 chars description) on the new row
      all("[data-nested-fields-target='container'] [data-nested-fields-target='row']:not(.hidden) textarea[aria-label='Bond description']").last.fill_in with: "x" * 301
      click_button "Save"

      assert_text "Character bonds description is too long"
      # Removed persisted row stays hidden; new unsaved bond is preserved
      assert_selector "[data-nested-fields-target='container'] [data-nested-fields-target='row']:not(.hidden)", count: 1

      find("[data-nested-fields-target='container'] [data-nested-fields-target='row']:not(.hidden) textarea[aria-label='Bond description']").fill_in with: ""
      click_button "Save"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    within("#bonds_character_#{kira.id}") do
      assert_selector "[data-bond-name]", text: "Bram"
      assert_no_selector "[data-bond-description]"
      assert_no_text "Fixer Rook"
      click_link "Edit Bonds"
    end

    # Remove final bond and verify empty state
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      first("[data-nested-fields-target='row'] button[aria-label='Remove bond']").click
      click_button "Save"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    within("#bonds_character_#{kira.id}") do
      assert_text "No bonds set."
    end
  end
end
