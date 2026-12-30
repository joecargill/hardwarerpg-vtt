require "test_helper"

class CharacterNotesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @gm = users(:gm)
    @outsider = users(:outsider)
    @bram = characters(:bram)
  end

  test "assigned player and GM see read-only notes with Edit Notes modal and can update notes" do
    sign_in_as(@alice)

    get character_path(@bram)
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)} textarea", count: 0
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)} a[href='#{edit_character_notes_path(@bram)}'][aria-label='Edit Notes']"
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)}", text: /No notes yet\./

    get edit_character_notes_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame h2", text: "Edit Notes"
    assert_select "turbo-frame#item_editor_frame textarea[name='character[notes]']"

    patch character_notes_path(@bram), params: { character: { notes: "Lead: Docks warehouse\nContact: Rook" } }
    assert_redirected_to character_path(@bram)
    assert_equal "Lead: Docks warehouse\nContact: Rook", @bram.reload.notes

    sign_in_as(@gm)
    get edit_character_notes_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    patch character_notes_path(@bram), params: { character: { notes: "GM reminder" } }
    assert_redirected_to character_path(@bram)
    assert_equal "GM reminder", @bram.reload.notes
  end

  test "other party player is rejected and sees read-only notes without Edit Notes" do
    @bram.update!(notes: "Secret stash\nBehind the bar")
    sign_in_as(@bob)

    get character_path(@bram)
    assert_response :success
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)} textarea", count: 0
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)} a[href='#{edit_character_notes_path(@bram)}']", count: 0
    assert_select "##{ActionView::RecordIdentifier.dom_id(@bram, :notes)}", text: /Secret stash/

    get edit_character_notes_path(@bram)
    assert_redirected_to character_path(@bram)

    patch character_notes_path(@bram), params: { character: { notes: "Hacked" } }
    assert_redirected_to character_path(@bram)
    assert_equal "Secret stash\nBehind the bar", @bram.reload.notes
  end

  test "non-party user receives 404" do
    sign_in_as(@outsider)

    get edit_character_notes_path(@bram)
    assert_response :not_found

    patch character_notes_path(@bram), params: { character: { notes: "Outsider" } }
    assert_response :not_found
    assert_nil @bram.reload.notes
  end

  test "rejects notes exceeding max length with 422" do
    sign_in_as(@alice)
    too_long = "x" * (Character::MAX_NOTES_LENGTH + 1)

    patch character_notes_path(@bram),
      params: { character: { notes: too_long } },
      headers: { "Turbo-Frame" => "item_editor_frame" }

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /too long/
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
