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

  test "character creation form rolls creds individually and via Roll All" do
    sign_in_as(users(:alice))
    visit new_party_character_path(parties(:iron_lanterns))

    find("button[aria-label='Roll for Creds (3d6 × 20)']").click
    creds_val = find_field("Creds").value.to_i
    assert_includes 60..360, creds_val
    assert_equal 0, creds_val % 20

    fill_in "Character Name", with: "Kira Vance"
    click_button "Roll All"
    rolled_creds = find_field("Creds").value.to_i
    assert_includes 60..360, rolled_creds
    assert_equal 0, rolled_creds % 20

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
    click_button "Roll All"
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
    click_button "Save"

    assert_text "Boundary Runner updated."
    assert_equal 18, character.reload.body_base
    assert_equal 18, character.control_base
  end

  test "edit character form omits creds, traits, and bonds while updating profile" do
    bram = characters(:bram)
    sign_in_as(users(:alice))
    visit character_path(bram)
    find("a[aria-label='Edit #{bram.name}']").click
    assert_current_path edit_character_path(bram)

    assert_no_field "Creds"
    assert_no_field "Physique"
    assert_no_selector "[aria-label='Bonds']"
    fill_in "Character Name", with: "Bramwell"
    click_button "Save"

    assert_text "Bramwell updated."
    assert_equal "Bramwell", bram.reload.name
  end

  test "mobile menu opens edge-to-edge, swaps button to close, and toggles theme" do
    alice = users(:alice)
    sign_in_as(alice)
    page.current_window.resize_to(390, 844)
    visit parties_path

    open_btn = find("button[aria-label='Open navigation menu']")
    open_rect = page.evaluate_script("document.querySelector(\"button[aria-label='Open navigation menu']\").getBoundingClientRect()")
    open_btn.click

    assert_selector "#mobile_nav_overlay > div", visible: true
    metrics = page.evaluate_script(<<~JS)
      (() => {
        const rect = document.querySelector('#mobile_nav_overlay > div').getBoundingClientRect();
        return {
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          vw: document.documentElement.clientWidth,
          vh: document.documentElement.clientHeight
        };
      })()
    JS
    assert_in_delta 0, metrics["left"], 1
    assert_in_delta 0, metrics["top"], 1
    assert_operator metrics["width"], :>=, 375
    assert_in_delta metrics["vh"], metrics["height"], 2

    close_btn = find("button[aria-label='Close navigation menu']")
    close_rect = page.evaluate_script("document.querySelector(\"button[aria-label='Close navigation menu']\").getBoundingClientRect()")
    assert_in_delta open_rect["left"], close_rect["left"], 2
    assert_in_delta open_rect["top"], close_rect["top"], 2

    initial_scheme = find("meta[name='color-scheme']", visible: :all)[:content]
    within("#mobile_nav_overlay") do
      find("button[data-theme-target='toggleButton']").click
    end

    expected_theme = initial_scheme == "dark" ? "light" : "dark"
    assert_selector "meta[name='color-scheme'][content='#{expected_theme}']", visible: :all
    40.times do
      break if alice.reload.theme == expected_theme
      sleep 0.05
    end
    assert_equal expected_theme, alice.reload.theme

    close_btn.click
    assert_no_selector "#mobile_nav_overlay", visible: true
  ensure
    page.current_window.resize_to(1400, 1400)
  end
end
