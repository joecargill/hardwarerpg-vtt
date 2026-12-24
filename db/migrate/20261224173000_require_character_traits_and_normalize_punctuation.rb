class RequireCharacterTraitsAndNormalizePunctuation < ActiveRecord::Migration[8.1]
  TRAITS = %w[ physique skin hair face speech clothing virtue vice ].freeze

  TRAIT_TABLES = {
    "physique" => %w[ Athletic Brawny Flabby Lanky Rugged Scrawny Short Statuesque Stout Towering ].freeze,
    "skin" => %w[ Birthmarked Marked Oily Rosy Scarred Soft Tanned Tattooed Weathered Webbed ].freeze,
    "hair" => %w[ Bald Braided Curly Filthy Frizzy Long Luxurious Oily Wavy Wispy ].freeze,
    "face" => %w[ Bony Broken Chiseled Elongated Pale Perfect Rakish Sharp Square Sunken ].freeze,
    "speech" => %w[ Blunt Booming Cryptic Droning Formal Gravelly Precise Squeaky Stuttering Whispery ].freeze,
    "clothing" => %w[ Antique Bloody Elegant Filthy Foreign Frayed Frumpy Livery Rancid Soiled ].freeze,
    "virtue" => %w[ Ambitious Cautious Courageous Disciplined Gregarious Honorable Humble Merciful Serene Tolerant ].freeze,
    "vice" => %w[ Aggressive Bitter Craven Deceitful Greedy Lazy Nervous Rude Vain Vengeful ].freeze
  }.freeze

  class MigrationCharacter < ActiveRecord::Base
    self.table_name = "characters"
  end

  class MigrationCharacterTrait < ActiveRecord::Base
    self.table_name = "character_traits"
  end

  class MigrationCharacterBond < ActiveRecord::Base
    self.table_name = "character_bonds"
  end

  def up
    MigrationCharacter.reset_column_information
    MigrationCharacterTrait.reset_column_information
    MigrationCharacterBond.reset_column_information

    MigrationCharacter.find_each do |character|
      updates = {}
      updates[:age] = rand(1..20) + rand(1..20) + 10 if character.age.nil?

      TRAITS.each do |trait|
        updates[trait] = TRAIT_TABLES.fetch(trait).sample if character.public_send(trait).blank?
      end

      character.update_columns(updates) if updates.any?
    end

    MigrationCharacterTrait.find_each do |trait|
      normalized_value = ensure_trailing_period(trait.value)
      updates = {}
      updates[:label] = "Custom" unless trait.label == "Custom"
      updates[:value] = normalized_value unless trait.value == normalized_value

      trait.update_columns(updates) if updates.any?
    end

    MigrationCharacterBond.find_each do |bond|
      normalized_description = ensure_trailing_period(bond.description)
      bond.update_columns(description: normalized_description) unless bond.description == normalized_description
    end

    change_column_null :characters, :age, false
    TRAITS.each do |trait|
      change_column_null :characters, trait, false
    end
  end

  def down
    change_column_null :characters, :age, true
    TRAITS.each do |trait|
      change_column_null :characters, trait, true
    end
  end

  private
    def ensure_trailing_period(value)
      text = value.to_s.strip
      text.empty? || text.end_with?(".") ? text : "#{text}."
    end
end
