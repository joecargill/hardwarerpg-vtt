require "test_helper"

class CosmeticCyberwareTest < ActiveSupport::TestCase
  setup do
    @bram = characters(:bram)
  end

  test "catalog cosmetic cyberware has cosmetic subtype and 0 Max CTL cost" do
    %w[ cybernetic-limb synthetic-skin glamour-hair ].each_with_index do |key, idx|
      item = @bram.pack.add_catalog_item!(key, slot_position: idx)
      assert item.cyberware_cosmetic?
      assert_equal [ "cosmetic" ], item.cyberware_subtypes
      assert_equal 0, item.effective_cyberware_ctl_cost
      assert_equal "0 CTL Cost", item.cyberware_ctl_cost_label
    end
  end

  test "cosmetic cyberware can be installed, moved, and restored when Max CTL is 0 without consuming Chrome Compressor offset" do
    @bram.update!(control_max: 2, control: 2)
    @bram.installed_cyberware.add_item!(name: "Implant 1", item_category: "cyberware")
    @bram.installed_cyberware.add_item!(name: "Implant 2", item_category: "cyberware")
    assert_equal 0, @bram.max_stat("control")

    glamour = @bram.pack.add_catalog_item!("glamour-hair", slot_position: 0)
    custom_cosmetic = @bram.pack.add_item!(name: "Neon Tattoo", slot_position: 1, item_category: "cyberware", cyberware_subtypes: %w[ cosmetic ])

    assert @bram.can_install_cyberware?(glamour)
    assert @bram.can_install_cyberware_items?([ glamour, custom_cosmetic ])

    @bram.install_cyberware!([ glamour, custom_cosmetic ])
    assert_equal @bram.installed_cyberware, glamour.reload.container
    assert_equal @bram.installed_cyberware, custom_cosmetic.reload.container
    assert_equal 0, @bram.reload.max_stat("control")

    # Trashing and restoring back to Installed Cyberware succeeds at Max CTL 0
    glamour.trash!
    glamour.restore!(for_user: users(:alice))
    assert glamour.reload.active?
    assert_equal @bram.installed_cyberware, glamour.container

    # Chrome Compressor (-3) offsets standard cyberware (+2) + extra (+1) without wasting offset on 0-cost cosmetic items
    compressor = @bram.pack.add_catalog_item!("chrome-compressor", slot_position: 0)
    extra = @bram.pack.add_item!(name: "Extra Optic", slot_position: 1, item_category: "cyberware")
    @bram.install_cyberware!([ compressor, extra ])
    # Standard: 2 + 1 = 3, Compressor: -3, Cosmetic: 0 + 0 -> net 0 -> Max CTL 2
    assert_equal 2, @bram.reload.max_stat("control")
  end

  test "cosmetic and advanced subtypes cannot be selected together" do
    item = @bram.pack.items.build(
      name: "Hybrid Implant",
      slot_position: 0,
      item_category: "cyberware",
      cyberware_subtypes: %w[ cosmetic advanced ],
      cyberware_ctl_cost: 2
    )

    assert_not item.valid?
    assert_includes item.errors[:base], "Cyberware cannot be both Cosmetic and Advanced"
  end
end
