class RaiseInstalledCyberwareCapacity < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      UPDATE containers
      SET capacity = 30
      WHERE owner_type = 'Character'
        AND kind = 'cyberware'
        AND capacity < 30
    SQL
  end

  def down
    execute <<~SQL
      UPDATE containers
      SET capacity = 20
      WHERE owner_type = 'Character'
        AND kind = 'cyberware'
        AND capacity = 30
    SQL
  end
end
