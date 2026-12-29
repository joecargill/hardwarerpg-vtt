module CharactersHelper
  def character_traits_summary(character)
    age = character.age
    age_unit = age == 1 ? "year" : "years"

    article = character.physique.to_s.strip.match?(/\A[aeiou]/i) ? "an" : "a"

    hair_part = if character.hair.to_s.strip.casecmp?("bald")
      [ "and is ", bold_trait("bald"), "." ]
    else
      [ "and ", *trait_with_noun(character.hair, "hair"), "." ]
    end

    clothing_part = if character.clothing.to_s.strip.casecmp?("livery")
      [ bold_trait("livery") ]
    else
      trait_with_noun(character.clothing, "clothing")
    end

    safe_join([
      bold_trait(age.to_s), " #{age_unit} old. ",
      "Has #{article} ", *trait_with_noun(character.physique, "physique"), ", ",
      *trait_with_noun(character.skin, "skin"), ", ",
      *hair_part,
      " Face is ", bold_trait(character.face.to_s.strip.downcase), ", ",
      "speech is ", bold_trait(character.speech.to_s.strip.downcase), ". ",
      "Wears ", *clothing_part, ". ",
      bold_trait(character.virtue.to_s.strip.upcase_first), ", but ",
      bold_trait(character.vice.to_s.strip.downcase), "."
    ])
  end

  def formatted_scar_number(number, total:)
    digits = [ [ total.to_i, number.to_i ].max.to_s.length, 2 ].max
    format("%0*d.", digits, number)
  end

  private
    def bold_trait(text)
      tag.strong(text, class: "font-semibold text-ink")
    end

    def trait_with_noun(value, noun)
      text = value.to_s.strip.downcase
      text.end_with?(noun) ? [ bold_trait(text) ] : [ bold_trait(text), " #{noun}" ]
    end
end
