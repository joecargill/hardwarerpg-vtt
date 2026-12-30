require "application_system_test_case"

class CharacterNotesTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @bram = characters(:bram)
  end

  test "owner types multiline notes, auto-saves on blur, and persists across reload" do
    sign_in_as(@alice)
    visit character_path(@bram)

    notes_text = "Met Fixer Rook at Pier 4.\nOwe 50 creds for the passkey."

    within("#notes_character_#{@bram.id}") do
      textarea = find("textarea")
      textarea.click
      textarea.fill_in with: notes_text
      find("h2", text: /Notes/i).click
      assert_selector "[data-character-notes-target='status']", text: /Saved/i
    end

    visit character_path(@bram)
    within("#notes_character_#{@bram.id}") do
      assert_equal notes_text, find("textarea").value
    end
  end

  test "non-manager sees read-only multiline notes without textarea" do
    @bram.update!(notes: "Line one\nLine two")
    sign_in_as(@bob)

    visit character_path(@bram)

    within("#notes_character_#{@bram.id}") do
      assert_no_selector "textarea"
      assert_text "Line one"
      assert_text "Line two"
    end
  end
end
