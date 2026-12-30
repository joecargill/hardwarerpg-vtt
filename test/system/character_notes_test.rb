require "application_system_test_case"

class CharacterNotesTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @bram = characters(:bram)
  end

  test "owner edits notes via modal with Cancel and Save Changes" do
    sign_in_as(@alice)
    visit character_path(@bram)

    within("#notes_character_#{@bram.id}") do
      assert_no_selector "textarea"
      assert_text "No notes yet."
      click_link "Edit Notes"
    end

    assert_selector "dialog#item_editor_dialog[open]"
    notes_layout = evaluate_script(<<~JS)
      (() => {
        const body = document.querySelector("dialog#item_editor_dialog .modal-body");
        const textarea = body.querySelector("textarea");
        const bodyRect = body.getBoundingClientRect();
        const textareaRect = textarea.getBoundingClientRect();
        const paddingBottom = parseFloat(getComputedStyle(body).paddingBottom);
        return {
          bodyInnerBottom: bodyRect.bottom - paddingBottom,
          textareaBottom: textareaRect.bottom,
          textareaHeight: textareaRect.height
        };
      })()
    JS
    assert_in_delta notes_layout["bodyInnerBottom"], notes_layout["textareaBottom"], 2
    assert_operator notes_layout["textareaHeight"], :>, 300

    within("dialog#item_editor_dialog") do
      assert_text "Edit Notes"
      fill_in "Notes", with: "Discarded draft"
      click_button "Cancel"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    within("#notes_character_#{@bram.id}") do
      assert_text "No notes yet."
      click_link "Edit Notes"
    end

    notes_text = "Met Fixer Rook at Pier 4.\nOwe 50 creds for the passkey."
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      fill_in "Notes", with: notes_text
      click_button "Save Changes"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    within("#notes_character_#{@bram.id}") do
      assert_text "Met Fixer Rook at Pier 4."
      assert_text "Owe 50 creds for the passkey."
    end

    visit character_path(@bram)
    within("#notes_character_#{@bram.id}") do
      assert_text "Met Fixer Rook at Pier 4."
      assert_text "Owe 50 creds for the passkey."
    end
  end

  test "non-manager sees read-only multiline notes without Edit Notes or textarea" do
    @bram.update!(notes: "Line one\nLine two")
    sign_in_as(@bob)

    visit character_path(@bram)

    within("#notes_character_#{@bram.id}") do
      assert_no_selector "textarea"
      assert_no_selector "a[aria-label='Edit Notes']"
      assert_text "Line one"
      assert_text "Line two"
    end
  end
end
