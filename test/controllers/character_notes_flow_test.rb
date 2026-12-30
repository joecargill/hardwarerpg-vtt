require "test_helper"

class CharacterNotesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @gm = users(:gm)
    @outsider = users(:outsider)
    @bram = characters(:bram)
  end

  test "assigned player updates notes via JSON and HTML" do
    sign_in_as(@alice)

    patch character_notes_path(@bram),
      params: { character: { notes: "Lead: Docks warehouse\nContact: Rook" } },
      as: :json

    assert_response :ok
    assert_equal({ "saved" => true, "notes" => "Lead: Docks warehouse\nContact: Rook" }, response.parsed_body)
    assert_equal "Lead: Docks warehouse\nContact: Rook", @bram.reload.notes

    patch character_notes_path(@bram),
      params: { character: { notes: "Updated via HTML" } },
      headers: { "Referer" => character_url(@bram) }

    assert_redirected_to character_url(@bram)
    assert_equal "Updated via HTML", @bram.reload.notes
  end

  test "gm updates notes" do
    sign_in_as(@gm)

    patch character_notes_path(@bram),
      params: { character: { notes: "GM reminder" } },
      as: :json

    assert_response :ok
    assert_equal "GM reminder", @bram.reload.notes
  end

  test "other party player is rejected and sees read-only notes" do
    sign_in_as(@bob)

    get character_path(@bram)
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)} textarea", count: 0
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)}", text: /No notes yet\./

    @bram.update!(notes: "Secret stash\nBehind the bar")

    get character_path(@bram)
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)} textarea", count: 0
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)}", text: /Secret stash/

    patch character_notes_path(@bram),
      params: { character: { notes: "Hacked" } },
      as: :json

    assert_response :see_other
    assert_equal "Secret stash\nBehind the bar", @bram.reload.notes
  end

  test "non-party user receives 404" do
    sign_in_as(@outsider)

    patch character_notes_path(@bram),
      params: { character: { notes: "Outsider" } },
      as: :json

    assert_response :not_found
    assert_nil @bram.reload.notes
  end

  test "rejects notes exceeding max length with 422 JSON or HTML alert" do
    sign_in_as(@alice)
    too_long = "x" * (Character::MAX_NOTES_LENGTH + 1)

    patch character_notes_path(@bram),
      params: { character: { notes: too_long } },
      as: :json

    assert_response :unprocessable_entity
    assert_match "too long", response.parsed_body["error"]
    assert_nil @bram.reload.notes

    patch character_notes_path(@bram),
      params: { character: { notes: too_long } },
      headers: { "Referer" => character_url(@bram) }

    assert_redirected_to character_url(@bram)
    assert_match "too long", flash[:alert]
    assert_nil @bram.reload.notes
  end

  test "character edit form omits notes and profile update ignores notes" do
    sign_in_as(@alice)

    get edit_character_path(@bram)
    assert_response :success
    assert_select "textarea[name='character[notes]']", count: 0

    patch character_path(@bram),
      params: { character: { name: @bram.name, notes: "Should be ignored" } }

    assert_redirected_to character_path(@bram)
    assert_nil @bram.reload.notes
  end
end
