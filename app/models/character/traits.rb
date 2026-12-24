module Character::Traits
  extend ActiveSupport::Concern

  TRAITS = %w[ physique skin hair face speech clothing virtue vice ].freeze
  PHRASED_TRAITS = %w[ physique skin hair face speech clothing ].freeze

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

  included do
    has_many :character_traits, -> { ordered }, dependent: :destroy, inverse_of: :character
    accepts_nested_attributes_for :character_traits, allow_destroy: true, reject_if: :blank_character_trait?

    has_many :character_bonds, -> { ordered }, dependent: :destroy, inverse_of: :character
    accepts_nested_attributes_for :character_bonds, allow_destroy: true, reject_if: :blank_character_bond?

    normalizes(*TRAITS, with: ->(value) { value.to_s.strip.presence })

    validates :age, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 999 }, allow_nil: true

    TRAITS.each do |trait|
      validates trait, length: { maximum: 80 }, allow_blank: true
    end
  end

  class_methods do
    def roll_age
      rand(1..20) + rand(1..20) + 10
    end

    def roll_trait(trait_name)
      TRAIT_TABLES.fetch(trait_name.to_s).sample
    end

    def roll_traits
      TRAITS.index_with { |trait| roll_trait(trait) }.symbolize_keys
    end
  end

  def filled_traits
    TRAITS.filter_map do |trait|
      value = public_send(trait)
      [ trait, value ] if value.present?
    end
  end

  def trait_list_items
    items = []
    items << "#{age} #{age == 1 ? 'year' : 'years'} old" if age.present?
    filled_traits.each do |trait, value|
      items << (PHRASED_TRAITS.include?(trait) ? "#{value} #{trait}" : value)
    end
    character_traits.each do |custom_trait|
      next if custom_trait.marked_for_destruction? || custom_trait.value.blank?

      items << custom_trait.value
    end
    items
  end

  def bond_list_items
    character_bonds.filter_map do |entry|
      next if entry.marked_for_destruction? || entry.description.blank?

      entry.description
    end
  end

  private
    def blank_character_trait?(attributes)
      attributes["id"].blank? && attributes["value"].blank?
    end

    def blank_character_bond?(attributes)
      attributes["id"].blank? && attributes["description"].blank?
    end
end
