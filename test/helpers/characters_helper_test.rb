require "test_helper"

class CharactersHelperTest < ActionView::TestCase
  test "character_traits_summary formats natural paragraph with bolded traits" do
    character = Character.new(
      age: 25,
      physique: "Towering",
      skin: "Scarred",
      hair: "Wispy",
      face: "Broken",
      speech: "Precise",
      clothing: "Antique",
      virtue: "Serene",
      vice: "Vengeful"
    )

    html = character_traits_summary(character)
    doc = Nokogiri::HTML::DocumentFragment.parse(html)

    assert_equal(
      "25 years old. Has a towering physique, scarred skin, and wispy hair. Face is broken, speech is precise. Wears antique clothing. Serene, but vengeful.",
      doc.text
    )
    assert_equal [
      "25",
      "towering",
      "scarred",
      "wispy",
      "broken",
      "precise",
      "antique",
      "Serene",
      "vengeful"
    ], doc.css("strong").map(&:text)
  end

  test "character_traits_summary handles singular age, vowel physique, bald hair, livery, and escaping" do
    character = Character.new(
      age: 1,
      physique: "Athletic",
      skin: "Oily",
      hair: "Bald",
      face: "Sharp",
      speech: "Blunt",
      clothing: "Livery",
      virtue: "Honorable",
      vice: "<Greedy>"
    )

    html = character_traits_summary(character)
    doc = Nokogiri::HTML::DocumentFragment.parse(html)

    assert_equal(
      "1 year old. Has an athletic physique, oily skin, and is bald. Face is sharp, speech is blunt. Wears livery. Honorable, but <greedy>.",
      doc.text
    )
    assert_equal [
      "1",
      "athletic",
      "oily",
      "bald",
      "sharp",
      "blunt",
      "livery",
      "Honorable",
      "<greedy>"
    ], doc.css("strong").map(&:text)
    assert_includes html, "&lt;greedy&gt;"
    assert_not_includes html, "<greedy>"
  end
end
