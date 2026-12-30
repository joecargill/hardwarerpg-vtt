require "application_system_test_case"

class ItemDialogFormsTest < ApplicationSystemTestCase
  setup do
    @user = users(:alice)
    @party = parties(:iron_lanterns)
    @bram = characters(:bram)
  end

  test "item form autofills cyberware from catalog, steps protection/trigger, and round-trips edit" do
    sign_in_as(@user)
    visit party_path(@party)

    within("##{dom_id(@bram)}") do
      find("a[aria-label='Add item to slot 1']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      fill_in "Name", with: "Kinetic Barrier"
      within("#catalog_suggestions_listbox") do
        find("button", text: /Kinetic Barrier/i, match: :first).click
      end

      assert_selector "[data-item-form-target='armorDisplay']", text: "+1 Armor"
      assert_selector "[data-item-form-target='triggerPanel'] [data-stepper-target='display']", text: "d4"

      within("[data-item-form-target='armorPanel']") do
        find("button[aria-label='Increase armor value']").click
      end
      assert_selector "[data-item-form-target='armorDisplay']", text: "+2 Armor"

      find("label", text: /\ABuffer\z/).click
      within("[data-item-form-target='bufferPanel']") do
        find("button[aria-label='Increase buffer value']").click
      end
      assert_selector "[data-item-form-target='bufferDisplay']", text: "2 Buffer"

      within("[data-item-form-target='triggerPanel']") do
        find("button[aria-label='Increase trigger die size']").click
      end
      assert_selector "[data-item-form-target='triggerPanel'] [data-stepper-target='display']", text: "d6"

      click_button "Add Item"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"

    item = @bram.pack.items.active.find_by!(name: "Kinetic Barrier")
    assert_equal "+2", item.armor_option
    assert_equal "2", item.buffer_option
    assert_equal 6, item.trigger_die_sides

    visit edit_item_path(item)
    assert_selector "[data-item-form-target='armorDisplay']", text: "+2 Armor"
    assert_selector "[data-item-form-target='bufferDisplay']", text: "2 Buffer"
    assert_selector "[data-item-form-target='triggerPanel'] [data-stepper-target='display']", text: "d6"
  end

  test "item form handles category toggles, steppers, petty size, and autocomplete escape" do
    sign_in_as(@user)
    visit party_path(@party)

    within("##{dom_id(@bram)}") do
      find("a[aria-label='Add item to slot 1']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      name_input = find("input[name='item[name]']")
      name_input.fill_in with: "Kuang"
      assert_selector "#catalog_suggestions_listbox li", minimum: 1
      name_input.send_keys(:arrow_down)
      name_input.send_keys(:escape)
      assert_no_selector "#catalog_suggestions_listbox"
      assert_selector "[data-item-dialog-content]"

      find("label", text: /\AWeapon\z/).click
      within("[data-item-form-target='diePanel']") do
        assert_selector "[data-item-form-target='dieDisplay']", text: "d4"
        find("button[aria-label='Increase die size']").click
        assert_selector "[data-item-form-target='dieDisplay']", text: "d6"
        find("label[for='item_dual_wield_toggle']").click
        assert_selector "[data-item-form-target='dieDisplay']", text: "d6+d6"
      end

      find("label", text: /\AHack\z/).click
      assert_no_selector "[data-item-form-target='dualWieldWrapper']"
      assert_selector "[data-item-form-target='dieDisplay']", text: "d6"

      find("label", text: /\AConsumable\z/).click
      within("[data-item-form-target='consumablePanel']") do
        assert_selector "[data-stepper-target='display']", text: "1"
        find("button[aria-label='Increase max uses']").click
        assert_selector "[data-stepper-target='display']", text: "2"
      end

      find("label", text: /\APetty\z/).click
      assert_no_selector "[data-item-form-target='nonPettyCategoryOption']"
      assert_no_selector "[data-item-form-target='gearTagsPanel']"
    end

    assert_selector "dialog#item_editor_dialog[open]"
  end

  test "container form autofills transport suggestions and steps capacity" do
    sign_in_as(@user)
    visit party_path(@party)

    click_link "+ Add Container"
    assert_selector "dialog#item_editor_dialog[open]"

    within("dialog#item_editor_dialog") do
      fill_in "Name", with: "Armored Van"
      within("#container_suggestions_listbox") do
        find("button", text: /Armored Van/i, match: :first).click
      end

      assert_equal "10", find_field("Slots").value
      find("button[aria-label='Increase slots']").click
      assert_equal "11", find_field("Slots").value

      click_button "Add Container"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    container = @party.containers.find_by!(name: "Armored Van")
    assert_equal 11, container.capacity

    within("##{dom_id(container)}") do
      find("a[href='#{edit_party_container_path(@party, container)}']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      find("button[aria-label='Decrease slots']").click
      assert_equal "10", find_field("Slots").value
      click_button "Save"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal 10, container.reload.capacity
  end

  test "condition modal toggles kind, source, severity stepper, and live preview" do
    sign_in_as(@user)
    visit character_path(@bram)

    find("a[aria-label='Add Condition']").click
    assert_selector "dialog#item_editor_dialog[open]"

    within("dialog#item_editor_dialog") do
      assert_no_selector "[data-condition-form-target='detailsPanel']"
      find("label", text: /\AWound\z/).click
      assert_selector "[data-condition-form-target='previewInjury']", text: "Grazed"
      assert_selector "[data-condition-form-target='previewTier']", text: /Superficial/i

      3.times { find("button[aria-label='Increase severity']").click }
      assert_selector "[data-stepper-target='display']", text: "4"
      assert_selector "[data-condition-form-target='previewInjury']", text: "Lodged projectile"
      assert_selector "[data-condition-form-target='previewTier']", text: /Serious/i

      find("label", text: /\ACutting\z/).click
      assert_selector "[data-condition-form-target='previewInjury']", text: "Heavy blood loss"

      find("label", text: /\AStrain\z/).click
      assert_no_selector "[data-condition-form-target='woundSourcePanel']"
      assert_selector "[data-condition-form-target='strainSourcePanel']", text: "Stress"
      assert_selector "[data-condition-form-target='previewInjury']", text: "Synaptic shock"

      click_button "Add"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    strain = @bram.pack.items.active.strains.find_by!(condition_value: 4)
    assert_equal "stress", strain.condition_source
  end

  test "creds modal stages Add/Remove and quick-adjust changes with session history until Save" do
    @bram.set_gold!(1250)
    sign_in_as(@user)
    visit character_path(@bram)

    within("#gold_character_#{@bram.id}") do
      find("a[href='#{edit_character_gold_path(@bram)}']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_selector "span.field-label", text: /\ACurrent\z/i
      assert_text(/Changes/i)
      assert_no_selector "[data-gold-modal-target='historyList'] li"
      assert_text(/New Total/i)
      assert_selector "[data-gold-modal-current]", text: "1,250"
      assert_selector "[data-gold-modal-total]", text: "1,250"
      assert_selector "[data-gold-modal-diff]", exact_text: "", visible: :all
      assert_no_text "Current:"
      assert_selector "input#gold_adjust_amount_input.field-number-stepper"
      assert_selector "button[disabled]", text: "Add"
      assert_selector "button[disabled]", text: "Remove"
      assert_selector "footer.modal-footer button", text: "Cancel"
      assert_selector "footer.modal-footer input[type='submit'][value='Save']"

      assert_selector "button[data-amount='10000']", text: "10k"
      assert_selector "button[data-amount='100000']", text: "100k"
      assert_selector "button[data-amount='1000000']", text: "1M"

      find("button[data-amount='100']").click
      find("button[data-amount='100']").click
      find("button[data-amount='1000']", text: "1k").click
      assert_equal "1200", find("#gold_adjust_amount_input").value
      assert_selector "[data-gold-modal-total]", text: "1,250"
      click_button "Add"

      assert_selector "[data-gold-modal-current]", text: "1,250"
      assert_selector "[data-gold-modal-total]", text: "2,450"
      assert_selector "[data-gold-modal-diff]", text: "+1,200"
      within("[data-gold-modal-target='historyList']") do
        assert_text "+1,200"
        assert_text "= 2,450"
      end

      find("button[data-amount='10']").click
      assert_equal "10", find("#gold_adjust_amount_input").value
      click_button "Remove"
      assert_selector "[data-gold-modal-total]", text: "2,440"
      assert_selector "[data-gold-modal-diff]", text: "+1,190"
      within("[data-gold-modal-target='historyList']") do
        assert_text "-10"
        assert_text "= 2,440"
      end

      find("button[aria-label='Increase amount']").click
      find("button[aria-label='Increase amount']").click
      find("button[aria-label='Decrease amount']").click
      assert_equal "1", find("#gold_adjust_amount_input").value
      click_button "Add"

      assert_selector "[data-gold-modal-current]", text: "1,250"
      assert_selector "[data-gold-modal-total]", text: "2,441"
      assert_selector "[data-gold-modal-diff]", text: "+1,191"
      assert_equal "", find("#gold_adjust_amount_input").value
      assert_equal 1250, @bram.reload.gold

      fill_in "Amount", with: "41"
      find("#gold_adjust_amount_input").send_keys(:enter)
      assert_selector "input#gold_adjust_amount_input"
      assert_equal "41", find("#gold_adjust_amount_input").value
      assert_equal 1250, @bram.reload.gold

      click_button "Remove"
      assert_selector "[data-gold-modal-current]", text: "1,250"
      assert_selector "[data-gold-modal-total]", text: "2,400"
      assert_selector "[data-gold-modal-diff]", text: "+1,150"
      assert_equal 1250, @bram.reload.gold

      click_button "Cancel"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal 1250, @bram.reload.gold

    within("#gold_character_#{@bram.id}") do
      find("a[href='#{edit_character_gold_path(@bram)}']").click
    end
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_text(/Changes/i)
      assert_no_selector "[data-gold-modal-target='historyList'] li"
      assert_selector "[data-gold-modal-diff]", exact_text: "", visible: :all
      fill_in "Amount", with: "250"
      click_button "Remove"
      assert_selector "[data-gold-modal-total]", text: "1,000"
      assert_selector "[data-gold-modal-diff]", text: "-250"

      fill_in "Amount", with: "250"
      click_button "Add"
      assert_selector "[data-gold-modal-total]", text: "1,250"
      assert_selector "[data-gold-modal-diff]", exact_text: "", visible: :all

      fill_in "Amount", with: "250"
      click_button "Add"
      assert_selector "[data-gold-modal-total]", text: "1,500"
      assert_selector "[data-gold-modal-diff]", text: "+250"
      click_button "Save"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal 1500, @bram.reload.gold

    visit party_path(@party)
    click_link "+ Add Container"
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      assert_selector "input#container_capacity_input.field-number-stepper"
      find("button[aria-label='Close']").click
    end
  end

  test "install cyberware modal supports multi-select up to remaining Max CTL" do
    @bram.update!(control_max: 2, control: 2)
    implant_a = @bram.pack.add_item!(name: "Optic Implant", slot_position: 0, item_category: "cyberware")
    implant_b = @bram.pack.add_item!(name: "Pain Editor", slot_position: 1, item_category: "cyberware")
    implant_c = containers(:car).add_item!(name: "Subdermal Armor", slot_position: 0, item_category: "cyberware", cyberware_subtypes: %w[ protection ], armor_option: "+1")

    sign_in_as(@user)
    visit character_path(@bram)

    find("a[aria-label='Install cyberware']").click
    assert_selector "dialog#item_editor_dialog[open]"

    within("dialog#item_editor_dialog") do
      assert_selector "button[type='submit'][disabled]"

      find("label", text: "Optic Implant").click
      assert_selector "button[type='submit']:not([disabled])", text: "Install"
      assert_selector "[data-cyberware-install-target='selectionSummary']", text: "Installing 1 cyberware (Max CTL → 1)"

      find("label", text: "Pain Editor").click
      assert_selector "button[type='submit']:not([disabled])", text: "Install"
      assert_selector "[data-cyberware-install-target='selectionSummary']", text: "Installing 2 cyberware (Max CTL → 0)"
      assert_selector "input#install_cyberware_item_#{implant_c.id}[disabled]", visible: :all

      find("label", text: "Optic Implant").click
      assert_selector "button[type='submit']:not([disabled])", text: "Install"
      assert_selector "input#install_cyberware_item_#{implant_c.id}:not([disabled])", visible: :all

      find("label", text: "Subdermal Armor").click
      assert_selector "button[type='submit']:not([disabled])", text: "Install"
      find("button[type='submit']").click
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal @bram.installed_cyberware, implant_b.reload.container
    assert_equal @bram.installed_cyberware, implant_c.reload.container
    assert_equal @bram.pack, implant_a.reload.container
  end

  test "item form autofills Full Body Conversion modifiers and Install modal accounts for Chrome Compressor offset" do
    @bram.update!(control_max: 4, control: 4)
    fbc = @bram.pack.add_catalog_item!("full-body-conversion", slot_position: 0)
    compressor = @bram.pack.add_catalog_item!("chrome-compressor", slot_position: 1)

    sign_in_as(@user)
    visit party_path(@party)

    within("##{dom_id(@bram)}") do
      find("a[aria-label='Add item to slot 3']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      fill_in "Name", with: "Chrome Compressor"
      within("#catalog_suggestions_listbox") do
        find("button", text: /Chrome Compressor/i, match: :first).click
      end

      assert_no_selector "input#item_cyberware_subtype_utility", visible: :all
      assert_selector "input#item_cyberware_subtype_advanced:checked", visible: :all
      assert_selector "[data-item-form-target='advancedPanel']"
      assert_selector "[data-item-form-target='advancedPanel']", text: /Install Cost/i
      assert_selector "[data-item-form-target='ctlCostDisplay']", text: "-3 CTL"

      # Toggling Advanced off hides the Advanced panel
      find("label", text: /\AAdvanced\z/).click
      assert_no_selector "[data-item-form-target='advancedPanel']"

      fill_in "Name", with: "Full Body Conversion"
      within("#catalog_suggestions_listbox") do
        find("button", text: /Full Body Conversion/i, match: :first).click
      end

      assert_selector "input#item_cyberware_subtype_protection:checked", visible: :all
      assert_selector "input#item_cyberware_subtype_advanced:checked", visible: :all
      assert_selector "[data-item-form-target='advancedPanel']"
      assert_selector "[data-item-form-target='ctlCostDisplay']", text: "5 CTL"
      assert_selector "input#item_modifier_set_body:checked", visible: :all
      assert_selector "input#item_modifier_delta_body[disabled]", visible: :all
      assert_selector "[data-item-form-target='modifierDisplay'][data-modifier-attr='body'][data-modifier-kind='set']", text: "19 BOD"
      find("button[aria-label='Close']").click
    end

    visit character_path(@bram)
    find("a[aria-label='Install cyberware']").click
    assert_selector "dialog#item_editor_dialog[open]"

    within("dialog#item_editor_dialog") do
      # FBC alone costs 5 > 4 Max CTL, so it starts disabled
      assert_selector "input#install_cyberware_item_#{fbc.id}[disabled]", visible: :all

      # Selecting Chrome Compressor (-3) unlocks FBC (net cost 2 <= 4)
      find("label", text: "Chrome Compressor").click
      assert_selector "[data-cyberware-install-target='selectionSummary']", text: "Installing 1 cyberware (Max CTL → 4)"
      assert_selector "input#install_cyberware_item_#{fbc.id}:not([disabled])", visible: :all

      find("label", text: "Full Body Conversion").click
      assert_selector "[data-cyberware-install-target='selectionSummary']", text: "Installing 2 cyberware (Max CTL → 2)"
      find("button[type='submit']").click
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal @bram.installed_cyberware, fbc.reload.container
    assert_equal @bram.installed_cyberware, compressor.reload.container
    assert_equal 19, @bram.reload.max_stat("body")
    assert_equal 2, @bram.max_stat("control")
  end

  test "advanced cyberware modal toggles modifier and override steppers in AGL BOD CTL order with mutual exclusion" do
    sign_in_as(@user)
    visit party_path(@party)

    within("##{dom_id(@bram)}") do
      find("a[aria-label='Add item to slot 2']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      fill_in "Name", with: "Reflex Booster"
      find("label", text: /\ACyberware\z/).click
      find("label", text: /\AAdvanced\z/).click

      assert_selector "[data-item-form-target='advancedPanel']"
      assert_selector "[data-item-form-target='ctlCostDisplay']", text: "1 CTL"

      # Verify alphabetical AGL, BOD, CTL order in both sections
      delta_labels = all("input[data-item-form-target='modifierToggle'][data-modifier-kind='delta']", visible: :all).map { |el| el.find(:xpath, "..").text.strip }
      set_labels = all("input[data-item-form-target='modifierToggle'][data-modifier-kind='set']", visible: :all).map { |el| el.find(:xpath, "..").text.strip }
      assert_equal %w[ AGL BOD CTL ], delta_labels
      assert_equal %w[ AGL BOD CTL ], set_labels

      # Toggling AGL in Attribute Modifiers reveals +1 AGL stepper and disables AGL in Attribute Overrides
      find("input#item_modifier_delta_agility", visible: :all).find(:xpath, "..").click
      assert_selector "[data-item-form-target='modifierDisplay'][data-modifier-attr='agility'][data-modifier-kind='delta']", text: "+1 AGL"
      assert_selector "input#item_modifier_set_agility[disabled]", visible: :all

      # Stepping down from +1 AGL skips 0 to -1 AGL
      find("button[aria-label='Decrease AGL modifier']").click
      assert_selector "[data-item-form-target='modifierDisplay'][data-modifier-attr='agility'][data-modifier-kind='delta']", text: "-1 AGL"

      # Toggling AGL back off hides the stepper and re-enables AGL in Attribute Overrides
      find("input#item_modifier_delta_agility", visible: :all).find(:xpath, "..").click
      assert_no_selector "[data-item-form-target='modifierDisplay'][data-modifier-attr='agility'][data-modifier-kind='delta']"
      assert_selector "input#item_modifier_set_agility:not([disabled])", visible: :all

      # Select AGL -1 modifier and BOD 11 override, then submit
      find("input#item_modifier_delta_agility", visible: :all).find(:xpath, "..").click
      find("button[aria-label='Decrease AGL modifier']").click
      find("input#item_modifier_set_body", visible: :all).find(:xpath, "..").click
      assert_selector "input#item_modifier_delta_body[disabled]", visible: :all
      assert_selector "[data-item-form-target='modifierDisplay'][data-modifier-attr='body'][data-modifier-kind='set']", text: "10 BOD"
      find("button[aria-label='Increase BOD override']").click
      assert_selector "[data-item-form-target='modifierDisplay'][data-modifier-attr='body'][data-modifier-kind='set']", text: "11 BOD"

      click_button "Add Item"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    booster = @bram.pack.items.active.find_by!(name: "Reflex Booster")
    assert_equal "-1 AGL, Max BOD 11", booster.attribute_modifier_label
  end

  test "cosmetic cyberware autofills 0 Max CTL and installs via modal even when Max CTL is 0" do
    @bram.update!(control_max: 1, control: 1)
    @bram.installed_cyberware.add_item!(name: "Smartlink", item_category: "cyberware")
    standard = @bram.pack.add_item!(name: "Standard Optic", slot_position: 0, item_category: "cyberware")

    sign_in_as(@user)
    visit party_path(@party)

    within("##{dom_id(@bram)}") do
      find("a[aria-label='Add item to slot 2']").click
    end

    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      fill_in "Name", with: "Glamour Hair"
      within("#catalog_suggestions_listbox") do
        find("button", text: /Glamour Hair/i, match: :first).click
      end

      assert_equal %w[ weapon protection trigger cosmetic advanced ],
        all("input[data-item-form-target='cyberwareSubtypeCheckbox']", visible: :all).map(&:value)
      assert_selector "input#item_cyberware_subtype_cosmetic:checked", visible: :all
      assert_selector "input#item_cyberware_subtype_advanced[disabled]", visible: :all
      assert_no_selector "[data-item-form-target='advancedPanel']"

      # Untoggling Cosmetic re-enables Advanced; toggling Advanced disables Cosmetic
      find("label", text: /\ACosmetic\z/).click
      assert_selector "input#item_cyberware_subtype_advanced:not([disabled])", visible: :all
      find("label", text: /\AAdvanced\z/).click
      assert_selector "input#item_cyberware_subtype_cosmetic[disabled]", visible: :all
      assert_selector "[data-item-form-target='advancedPanel']"

      # Switch back to Cosmetic before submitting
      find("label", text: /\AAdvanced\z/).click
      find("label", text: /\ACosmetic\z/).click
      assert_selector "input#item_cyberware_subtype_advanced[disabled]", visible: :all
      assert_no_selector "[data-item-form-target='advancedPanel']"
      click_button "Add Item"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    glamour = @bram.pack.items.active.find_by!(name: "Glamour Hair")

    visit character_path(@bram)
    find("a[aria-label='Install cyberware']").click
    assert_selector "dialog#item_editor_dialog[open]"

    within("dialog#item_editor_dialog") do
      assert_selector "input#install_cyberware_item_#{standard.id}[disabled]", visible: :all
      assert_selector "input#install_cyberware_item_#{glamour.id}:not([disabled])", visible: :all

      find("label", text: "Glamour Hair").click
      assert_selector "[data-cyberware-install-target='selectionSummary']", text: "Installing 1 cyberware (Max CTL → 0)"
      find("button[type='submit']").click
    end

    assert_no_selector "dialog#item_editor_dialog[open]"
    assert_equal @bram.installed_cyberware, glamour.reload.container
    assert_equal 0, @bram.reload.max_stat("control")
  end

  test "opening a modal dialog locks background page scroll until closed" do
    sign_in_as(@user)
    visit party_path(@party)

    initial_scroll_styles = evaluate_script(<<~JS)
      [
        getComputedStyle(document.documentElement).overflowY,
        getComputedStyle(document.body).overflowY
      ]
    JS
    assert_not_equal "hidden", initial_scroll_styles[0]
    assert_not_equal "hidden", initial_scroll_styles[1]

    first("a[aria-label='Add item to slot 1']").click
    assert_selector "dialog#item_editor_dialog[open]"

    locked_scroll_styles = evaluate_script(<<~JS)
      [
        getComputedStyle(document.documentElement).overflowY,
        getComputedStyle(document.body).overflowY,
        getComputedStyle(document.documentElement).overscrollBehaviorY,
        getComputedStyle(document.body).overscrollBehaviorY
      ]
    JS
    assert_equal %w[ hidden hidden none none ], locked_scroll_styles

    within("dialog#item_editor_dialog") do
      click_button "Cancel"
    end
    assert_no_selector "dialog#item_editor_dialog[open]"

    restored_scroll_styles = evaluate_script(<<~JS)
      [
        getComputedStyle(document.documentElement).overflowY,
        getComputedStyle(document.body).overflowY
      ]
    JS
    assert_not_equal "hidden", restored_scroll_styles[0]
    assert_not_equal "hidden", restored_scroll_styles[1]
  end

  test "item show uses auto-height modal and edit uses full-height modal with Cancel returning to show" do
    item = containers(:bram_pack).add_item!(name: "Kuang X.20", item_category: "weapon", die_sides: 8, slot_position: 0)

    sign_in_as(@user)
    visit character_path(@bram)

    within("##{dom_id(@bram)}") do
      click_link "Kuang X.20"
    end
    assert_selector "dialog#item_editor_dialog[open]"

    show_metrics = evaluate_script(<<~JS)
      (() => {
        const dialog = document.querySelector("dialog#item_editor_dialog");
        const content = dialog.querySelector("[data-item-dialog-content].modal-dialog");
        const header = content.querySelector(".modal-header");
        const body = content.querySelector(".modal-body");
        const footer = content.querySelector(".modal-footer");
        const moveLink = footer.querySelector("a");
        return {
          contentHeight: content.getBoundingClientRect().height,
          contentWidth: content.getBoundingClientRect().width,
          headerWidth: header.getBoundingClientRect().width,
          footerWidth: footer.getBoundingClientRect().width,
          headerPaddingLeft: getComputedStyle(header).paddingLeft,
          bodyPaddingLeft: getComputedStyle(body).paddingLeft,
          footerPaddingLeft: getComputedStyle(footer).paddingLeft,
          bodyOverflowY: getComputedStyle(body).overflowY,
          dialogScrollDiff: dialog.scrollHeight - dialog.clientHeight,
          moveIsPrimary: moveLink.classList.contains("btn-primary")
        };
      })()
    JS

    assert_in_delta show_metrics["contentWidth"], show_metrics["headerWidth"], 1
    assert_in_delta show_metrics["contentWidth"], show_metrics["footerWidth"], 1
    assert_equal "24px", show_metrics["headerPaddingLeft"]
    assert_equal "24px", show_metrics["bodyPaddingLeft"]
    assert_equal "24px", show_metrics["footerPaddingLeft"]
    assert_equal "auto", show_metrics["bodyOverflowY"]
    assert_operator show_metrics["dialogScrollDiff"], :<=, 1
    assert show_metrics["moveIsPrimary"]

    within("dialog#item_editor_dialog") do
      click_link "Edit"
      assert_selector "h2", text: "Edit Item"
    end

    edit_height = evaluate_script("document.querySelector('dialog#item_editor_dialog [data-item-dialog-content].modal-dialog').getBoundingClientRect().height")
    assert_operator show_metrics["contentHeight"], :<, edit_height

    within("dialog#item_editor_dialog") do
      click_link "Cancel"
      assert_selector "h2", text: "Kuang X.20"
    end
  end
end
