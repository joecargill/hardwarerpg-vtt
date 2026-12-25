require "test_helper"

class ItemAttributeModifiersTest < ActiveSupport::TestCase
  setup do
    @bram = characters(:bram)
    @car = containers(:car)
  end

  test "attribute modifiers are only supported on cyberware and non-Advanced cyberware always costs 1 Max CTL" do
    gear = @bram.pack.add_item!(
      name: "Exo Rig",
      slot_position: 0,
      item_category: "gear",
      body_modifier_option: "+2"
    )
    assert gear.valid?
    assert_not gear.has_attribute_modifiers?
    assert_nil gear.cyberware_ctl_cost
    assert_equal 14, @bram.reload.max_stat("body")

    # Non-Advanced cyberware clears modifiers and resets CTL cost to 1
    implant = @bram.pack.add_item!(
      name: "Basic Implant",
      slot_position: 1,
      item_category: "cyberware",
      cyberware_subtypes: %w[ advanced ],
      body_modifier_option: "+2",
      agility_modifier_option: "-1",
      control_modifier_option: "=6",
      cyberware_ctl_cost: 3
    )
    assert_equal "-1 AGL, +2 BOD, Max CTL 6", implant.attribute_modifier_label
    assert_equal 3, implant.effective_cyberware_ctl_cost

    implant.update_details!(name: "Basic Implant", item_category: "cyberware", cyberware_subtypes: [])
    implant.reload
    assert_not implant.has_attribute_modifiers?
    assert_equal 1, implant.effective_cyberware_ctl_cost
    assert_equal [], implant.cyberware_subtypes
  end

  test "Full Body Conversion sets Max BOD to 19, costs 5 Max CTL, and restores cleanly on uninstall" do
    @bram.update!(body_max: 13, body: 13, control_max: 9, control: 9)
    fbc = @bram.pack.add_catalog_item!("full-body-conversion", slot_position: 0)

    # Carried in pack: no effect yet
    assert_equal 13, @bram.max_stat("body")
    assert_equal 9, @bram.max_stat("control")

    fbc.move_to!(target_container: @bram.installed_cyberware)
    @bram.reload
    assert_equal 19, @bram.max_stat("body")
    assert_equal 4, @bram.max_stat("control")
    assert_equal 4, @bram.effective_stat("control")

    # Raise current BOD up to 19 and verify recovery restores to 19
    @bram.adjust_stat!("body", 6)
    assert_equal 19, @bram.reload.body
    @bram.update!(body: 5)
    @bram.recover!(days: 1, treatment: "home", restore_attributes: true)
    assert_equal 19, @bram.reload.body

    # Uninstalling drops Max BOD back to 13 without breaking unrelated character saves
    fbc.move_to!(target_container: @bram.pack)
    @bram.reload
    assert_equal 13, @bram.max_stat("body")
    assert_equal 13, @bram.effective_stat("body")
    assert_equal 9, @bram.max_stat("control")
    assert @bram.update!(name: "Bramwell")
  end

  test "Chrome Compressor offsets up to 3 other cyberware without raising Max CTL above Base CTL" do
    @bram.update!(control_max: 5, control: 5)
    5.times do |i|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{i}",
        item_category: "cyberware"
      )
    end
    assert_equal 0, @bram.max_stat("control")
    assert_not @bram.can_install_cyberware?

    # Chrome Compressor can be installed even when Max CTL is 0 because it reduces net cost
    compressor = @bram.pack.add_catalog_item!("chrome-compressor", slot_position: 0)
    assert_equal "-3 CTL Cost", compressor.cyberware_ctl_cost_label
    assert @bram.can_install_cyberware?(compressor)
    compressor.move_to!(target_container: @bram.installed_cyberware)

    # 5 standard (+5) + Chrome Compressor (-3) = net 2 cost -> Max CTL 3 (never > Base CTL)
    assert_equal 3, @bram.reload.max_stat("control")

    # Installing a second Chrome Compressor cannot raise Max CTL above control_max (5)
    compressor_two = @bram.pack.add_catalog_item!("chrome-compressor", slot_position: 0)
    compressor_two.move_to!(target_container: @bram.installed_cyberware)
    assert_equal 5, @bram.reload.max_stat("control")
  end

  test "batch install sorts Chrome Compressor before Full Body Conversion" do
    @bram.update!(control_max: 4, control: 4)
    fbc = @bram.pack.add_catalog_item!("full-body-conversion", slot_position: 0)
    compressor = @bram.pack.add_catalog_item!("chrome-compressor", slot_position: 1)

    # Alone, FBC costs 5 > 4 Max CTL
    assert_not @bram.can_install_cyberware?(fbc)
    # Together: 5 + (-3) = 2 <= 4 Max CTL
    assert @bram.can_install_cyberware_items?([ fbc, compressor ])

    @bram.install_cyberware!([ fbc, compressor ])
    assert_equal @bram.installed_cyberware, fbc.reload.container
    assert_equal @bram.installed_cyberware, compressor.reload.container
    assert_equal 2, @bram.reload.max_stat("control")
    assert_equal 19, @bram.max_stat("body")
  end
end
