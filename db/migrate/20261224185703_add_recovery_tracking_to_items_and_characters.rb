class AddRecoveryTrackingToItemsAndCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :recovery_progress, :integer, default: 0, null: false
    add_column :characters, :peak_recovered_wound_severity, :integer
    add_column :characters, :peak_recovered_strain_severity, :integer
  end
end
