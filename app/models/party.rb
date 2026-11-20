class Party < ApplicationRecord
  include GoldHolder

  broadcasts_refreshes

  has_many :characters, -> { order(:created_at, :id) }, dependent: :destroy
  has_many :containers, -> { order(:position, :id) }, as: :owner, dependent: :destroy
  has_many :all_containers, class_name: "Container", dependent: :destroy
  has_many :items, dependent: :destroy

  validates :name, presence: true

  def trashed_items
    items.trashed.includes(container: :owner).order(trashed_at: :desc)
  end

  def create_container_from_preset!(kind)
    preset = Container::PRESETS.fetch(kind.to_s)
    next_position = (containers.maximum(:position) || -1) + 1
    containers.create!(
      party: self,
      name: preset[:name],
      capacity: preset[:capacity],
      kind: kind.to_s,
      position: next_position
    )
  end
end
