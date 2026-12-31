require "application_system_test_case"

class CharacterBackgroundTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
  end

  test "selecting and rolling Background on New and Edit Character updates the live description preview" do
    sign_in_as(@alice)
    visit new_party_character_path(@party)

    assert_selector "select[name='character[background]']"
    assert_no_selector "[data-character-form-target='backgroundDescription']", visible: true

    select "Nomad", from: "Background"
    assert_selector "[data-character-form-target='backgroundDescription']",
      text: Background.find!("nomad").description,
      visible: true

    find("button[data-field-key='background']").click
    selected_key = find("select[name='character[background]']").value
    assert_includes Background.keys, selected_key
    assert_selector "[data-character-form-target='backgroundDescription']",
      text: Background.find!(selected_key).description,
      visible: true

    visit edit_character_path(@bram)
    assert_equal @bram.background, find("select[name='character[background]']").value
    assert_selector "[data-character-form-target='backgroundDescription']",
      text: @bram.background_description,
      visible: true

    select "Street Kid", from: "Background"
    assert_selector "[data-character-form-target='backgroundDescription']",
      text: Background.find!("street_kid").description,
      visible: true
  end

  test "Character View displays Background inline before party name with a clickable description popover" do
    sign_in_as(@alice)
    visit character_path(@bram)

    within("#subtitle_character_#{@bram.id}") do
      assert_selector "details[data-controller='popover'][data-popover-initialized='true']"
      assert_text(/#{Regexp.escape(@bram.background_name)}\s+·\s+#{Regexp.escape(@party.name)}/)

      find("details[data-character-background] summary").click
      assert_selector "details[data-character-background][open] summary[aria-expanded='true']"
      assert_selector "[data-popover-target='panel']", text: @bram.background_description, visible: true

      find("details[data-character-background] summary").send_keys(:escape)
      assert_selector "details[data-character-background]:not([open]) summary[aria-expanded='false']"
    end
  end

  test "Party View List View displays Background right-aligned in the module header bar alongside stats and status" do
    @bram.update!(stamina: 0)
    sign_in_as(@alice)
    visit party_path(@party)

    assert_selector "[data-section-toggle-initialized='true']"
    find("button[aria-label='List view']").click

    within("[data-view-mode-target='list'] #list_row_character_#{@bram.id}") do
      within("header .panel-module-bar") do
        assert_selector "[data-character-background]", text: @bram.background_name
      end
      assert_selector "[data-character-status]", text: /Exposed/i
    end
  end
end
