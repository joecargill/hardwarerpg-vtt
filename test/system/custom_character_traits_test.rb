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
        fill_in "Custom trait", with: "Orbital Dock 7"
      end

      click_button "Add Trait"
      rows = all("[data-nested-fields-target='row']")
      within(rows.last) do
        fill_in "Custom trait", with: "Remove me"
        click_button "Remove custom trait"
      end

      assert_selector "[data-nested-fields-target='row']", count: 1
    end

    click_button "Create Character"

    assert_text "Kira Vance joined The Iron Lanterns."
    kira = @party.characters.find_by!(name: "Kira Vance")
    within("#traits_character_#{kira.id}") do
      assert_text(/#{kira.age} years? old\./)
      assert_text "Orbital Dock 7."
      assert_no_text "Remove me"
    end
    assert_equal [ [ "Custom", "Orbital Dock 7." ] ], kira.character_traits.pluck(:label, :value)
  end

  test "add, edit, and remove traits and custom traits via Edit Traits modal" do
    @bram.character_traits.create!(value: "Dock 4")
    @bram.character_traits.create!(value: "Left cheek")

    sign_in_as(@user)
    visit character_path(@bram)

    within("#traits_character_#{@bram.id}") do
      click_link "Edit Traits"
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_text "Edit Traits"
      fill_in "Physique", with: "Brawny"
      find("button[aria-label='Roll for Virtue (d10)']").click
      assert_includes Character::Traits::TRAIT_TABLES["virtue"], find_field("Virtue").value

      within("[aria-label='Custom Traits']") do
        rows = all("[data-nested-fields-target='row']")
        assert_equal 2, rows.size

        within(rows[0]) do
          fill_in "Custom trait", with: "Dock 9"
        end

        within(rows[1]) do
          click_button "Remove custom trait"
        end

        click_button "Add Trait"
        visible_rows = all("[data-nested-fields-target='row']:not(.hidden)")
        assert_equal 2, visible_rows.size
        within(visible_rows.last) do
          fill_in "Custom trait", with: "Brick"
        end
      end

      click_button "Save Changes"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    within("#traits_character_#{@bram.id}") do
      assert_text "brawny physique"
      assert_text "Dock 9."
      assert_text "Brick."
      assert_no_text "Left cheek."
    end

    assert_equal "Brawny", @bram.reload.physique
    assert_equal [ [ "Custom", "Dock 9." ], [ "Custom", "Brick." ] ],
      @bram.character_traits.reload.pluck(:label, :value)
  end
end
