class CreateCharacterBonds < ActiveRecord::Migration[8.1]
  class MigrationCharacter < ActiveRecord::Base
    self.table_name = "characters"
  end

  class MigrationCharacterBond < ActiveRecord::Base
    self.table_name = "character_bonds"
  end

  def up
    create_table :character_bonds do |t|
      t.references :character, null: false, foreign_key: true
      t.string :description, null: false
      t.integer :position, null: false, default: 0

      t.timestamps
    end

    add_index :character_bonds, %i[ character_id position ]

    MigrationCharacterBond.reset_column_information

    MigrationCharacter.where.not(bond: [ nil, "" ]).find_each do |character|
      lines = character.bond.to_s.lines.map(&:strip).reject(&:blank?)
      lines.each_with_index do |description, position|
        MigrationCharacterBond.create!(
          character_id: character.id,
          description: description,
          position: position
        )
      end
    end

    remove_column :characters, :bond, :text
  end

  def down
    add_column :characters, :bond, :text
    MigrationCharacter.reset_column_information

    MigrationCharacterBond.order(:character_id, :position, :id).group_by(&:character_id).each do |character_id, bonds|
      MigrationCharacter.where(id: character_id).update_all(bond: bonds.map(&:description).join("\n"))
    end

    drop_table :character_bonds
  end
end
