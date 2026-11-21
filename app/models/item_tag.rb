class ItemTag < ApplicationRecord
  belongs_to :item, touch: true, inverse_of: :item_tags

  validates :name, presence: true,
                   inclusion: { in: Item::Taggable::TAGS },
                   uniqueness: { scope: :item_id }
end
