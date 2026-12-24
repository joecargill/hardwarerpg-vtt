require "application_system_test_case"

class CustomCharacterTraitsTest < ApplicationSystemTestCase
  setup do
    @user = users(:alice)
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
  end

  test "add and remove custom traits on new character form" do
    sign_in_as(@user)
    visit new_party_character_path(@party)

    fill_in "Character Name", with: "Kira Vance"
    click_button "Roll All"

    within("[aria-label='Custom Traits']") do
      click_button "Add Trait"
      rows = all("[data-nested-fields-target='row']")
      within(rows.last) do
        fill_in "Trait Name", with: "Origin"
        fill_in "Trait Value", with: "Orbital Dock 7"
      end

      click_button "Add Trait"
      rows = all("[data-nested-fields-target='row']")
      within(rows.last) do
        fill_in "Trait Name", with: "Temporary"
        fill_in "Trait Value", with: "Remove me"
        click_button "Remove custom trait"
      end

      assert_selector "[data-nested-fields-target='row']", count: 1
    end

    click_button "Create Character"

    assert_text "Kira Vance joined The Iron Lanterns."
    kira = @party.characters.find_by!(name: "Kira Vance")
    within("#traits_character_#{kira.id}") do
      assert_text(/Origin/i)
      assert_text "Orbital Dock 7"
      assert_no_text(/Temporary/i)
    end
  end

  test "add, edit, and remove custom traits on edit character form" do
    @bram.character_traits.create!(label: "Origin", value: "Dock 4")
    @bram.character_traits.create!(label: "Scar", value: "Left cheek")

    sign_in_as(@user)
    visit edit_character_path(@bram)

    within("[aria-label='Custom Traits']") do
      rows = all("[data-nested-fields-target='row']")
      assert_equal 2, rows.size

      within(rows[0]) do
        fill_in "Trait Value", with: "Dock 9"
      end

      within(rows[1]) do
        click_button "Remove custom trait"
      end

      click_button "Add Trait"
      visible_rows = all("[data-nested-fields-target='row']:not(.hidden)")
      assert_equal 2, visible_rows.size
      within(visible_rows.last) do
        fill_in "Trait Name", with: "Callsign"
        fill_in "Trait Value", with: "Brick"
      end
    end

    click_button "Save Changes"

    assert_text "#{@bram.name} updated."
    within("#traits_character_#{@bram.id}") do
      assert_text(/Origin/i)
      assert_text "Dock 9"
      assert_text(/Callsign/i)
      assert_text "Brick"
      assert_no_text(/Scar/i)
    end

    assert_equal [ [ "Origin", "Dock 9" ], [ "Callsign", "Brick" ] ],
      @bram.character_traits.reload.pluck(:label, :value)
  end
end
