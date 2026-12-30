require "test_helper"

class CharacterNotesTest < ActiveSupport::TestCase
  setup do
    @bram = characters(:bram)
  end

  test "notes default to nil and allow nil" do
    assert_nil @bram.notes
    assert @bram.valid?
  end

  test "persists multiline text without stripping formatting" do
    multiline = "  Line one\n\nLine two with trailing space  "
    @bram.update!(notes: multiline)

    assert_equal multiline, @bram.reload.notes
  end

  test "accepts notes up to MAX_NOTES_LENGTH and rejects longer notes" do
    @bram.notes = "a" * Character::MAX_NOTES_LENGTH
    assert @bram.valid?

    @bram.notes = "a" * (Character::MAX_NOTES_LENGTH + 1)
    assert_not @bram.valid?
    assert_includes @bram.errors[:notes], "is too long (maximum is #{Character::MAX_NOTES_LENGTH} characters)"
  end

  test "updating notes touches party" do
    party = @bram.party
    original_updated_at = party.updated_at

    travel 1.minute do
      @bram.update!(notes: "Met Fixer Rook at the docks.")
      assert_operator party.reload.updated_at, :>, original_updated_at
    end
  end
end
