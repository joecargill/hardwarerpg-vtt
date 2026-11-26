require "test_helper"

class CharacterCreationFlowTest < ActionDispatch::IntegrationTest
  setup do
    @party = parties(:iron_lanterns)
    @alice = users(:alice)
    @gm = users(:gm)
  end

  test "all Character::Draft starter keys exist in CatalogItem" do
    keys = (
      Character::Draft::STARTER_WEAPONS +
      Character::Draft::AMMO_BY_GROUP.values +
      Character::Draft::STARTER_ARMOR +
      Character::Draft::STARTER_MEDICAL +
      Character::Draft::STARTER_GEAR +
      Character::Draft::STARTER_PETTY +
      Character::Draft::STARTER_CYBERWARE
    ).uniq

    keys.each do |key|
      assert_not_nil CatalogItem.find(key), "Expected CatalogItem #{key} to exist"
    end
  end

  test "party page links + Add Character to the full-page character creator" do
    sign_in_as(@alice)
    get party_path(@party)
    assert_response :success
    assert_select "a[href='#{new_party_character_path(@party)}']", text: "+ Add Character"
    assert_select "form[action='#{party_characters_path(@party)}']", count: 0
  end

  test "full-page character creator previews rolled character, supports re-roll preserving name, and confirms creation" do
    sign_in_as(@alice)

    get new_party_character_path(@party)
    assert_response :success
    assert_select "h1", text: "New Character"
    assert_select "input[name='character[name]'][required]"
    assert_select "button", text: "Re-roll Character"
    assert_select "button", text: "Confirm"

    # Re-roll preserves typed name
    get new_party_character_path(@party), params: { name: "Kira Vance" }
    assert_response :success
    assert_select "input[name='character[name]'][value='Kira Vance']"

    token = css_select("input[name='draft_token']").first["value"]
    draft = Character::Draft.from_token(token, name: "Kira Vance")

    assert_difference -> { @party.characters.count }, 1 do
      post party_characters_path(@party), params: {
        draft_token: token,
        character: { name: "Kira Vance" }
      }
    end

    assert_redirected_to party_path(@party)
    kira = @party.characters.find_by!(name: "Kira Vance")
    assert_equal @alice, kira.user
    assert_equal draft.body_base, kira.body_base
    assert_equal draft.agility_base, kira.agility_base
    assert_equal draft.control_base, kira.control_base
    assert_equal draft.effective_control_max, kira.max_stat("control")
    assert_equal draft.stamina_max, kira.stamina_max
    assert_equal draft.gold, kira.gold
    assert_equal draft.installed_cyberware_items.map(&:name), kira.installed_cyberware.items.active.order(:id).map(&:name)
    assert_equal draft.pack_items.map(&:name), kira.pack.items.active.slotted.order(:id).map(&:name)
    assert_equal draft.petty_items.map(&:name), kira.pack.items.active.petty.order(:id).map(&:name)
  end

  test "GM confirming character creation creates an unassigned character" do
    sign_in_as(@gm)
    draft = Character::Draft.roll(name: "Mateo Silva")

    assert_difference -> { @party.characters.count }, 1 do
      post party_characters_path(@party), params: {
        draft_token: draft.to_token,
        character: { name: "Mateo Silva" }
      }
    end

    mateo = @party.characters.find_by!(name: "Mateo Silva")
    assert mateo.unassigned?
  end

  test "blank name re-renders character creator with 422 and preserves rolled draft" do
    sign_in_as(@alice)
    draft = Character::Draft.roll

    assert_no_difference -> { @party.characters.count } do
      post party_characters_path(@party), params: {
        draft_token: draft.to_token,
        character: { name: "   " }
      }
    end

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Name can't be blank/
    returned_token = css_select("input[name='draft_token']").first["value"]
    returned_draft = Character::Draft.from_token(returned_token)
    assert_equal draft.body_base, returned_draft.body_base
    assert_equal draft.pack_item_keys, returned_draft.pack_item_keys
  end
end
