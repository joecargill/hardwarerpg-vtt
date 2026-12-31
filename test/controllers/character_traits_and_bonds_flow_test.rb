require "test_helper"

class CharacterTraitsAndBondsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @gm = users(:gm)
    @outsider = users(:outsider)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
  end

  test "owner and GM can edit traits and custom traits while other players and outsiders cannot" do
    custom = @bram.character_traits.create!(value: "Dock 4")

    sign_in_as(@alice)
    get edit_character_traits_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame h2", text: "Edit Traits"
    assert_select "input[name='character[physique]'][value='#{@bram.physique}']"
    assert_select "button[data-action='click->character-form#rollField']", count: 8
    assert_select "button.w-full[data-action='click->nested-fields#add']", text: /Add Trait/

    patch character_traits_path(@bram), params: {
      character: {
        physique: "Brawny",
        skin: "Weathered",
        character_traits_attributes: {
          "0" => { id: custom.id, value: "Dock 9", _destroy: "0" },
          "1" => { value: "Zero-G hum", _destroy: "0" }
        }
      }
    }
    assert_redirected_to character_path(@bram)
    assert_equal "Brawny", @bram.reload.physique
    assert_equal "Weathered", @bram.skin
    assert_equal [ "Dock 9.", "Zero-G hum." ], @bram.custom_trait_list_items

    # Validation error returns 422 and preserves unsaved rows
    patch character_traits_path(@bram), params: {
      character: {
        physique: "",
        character_traits_attributes: {
          "0" => { id: custom.id, value: "Dock 9", _destroy: "1" },
          "1" => { value: "Unsaved trait", _destroy: "0" }
        }
      }
    }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Physique can't be blank/
    assert_select "input[value='Unsaved trait']"

    # Another party player cannot edit Bram's traits
    sign_in_as(@bob)
    get edit_character_traits_path(@bram)
    assert_redirected_to character_path(@bram)
    patch character_traits_path(@bram), params: { character: { physique: "Flabby" } }
    assert_redirected_to character_path(@bram)
    assert_equal "Brawny", @bram.reload.physique

    # GM can edit any character's traits in the party
    sign_in_as(@gm)
    get edit_character_traits_path(@lyra), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    patch character_traits_path(@lyra), params: { character: { virtue: "Honorable" } }
    assert_redirected_to character_path(@lyra)
    assert_equal "Honorable", @lyra.reload.virtue

    # Outsider gets 404
    sign_in_as(@outsider)
    get edit_character_traits_path(@bram)
    assert_response :not_found
    patch character_traits_path(@bram), params: { character: { physique: "Flabby" } }
    assert_response :not_found
  end

  test "owner and GM can edit bonds including empty submissions while other players and outsiders cannot" do
    sign_in_as(@alice)
    get edit_character_bonds_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame h2", text: "Edit Bonds"
    assert_select "button.w-full[data-action='click->nested-fields#add']", text: /Add Bond/

    # Submitting with zero bonds succeeds cleanly without ParameterMissing
    patch character_bonds_path(@bram)
    assert_redirected_to character_path(@bram)
    assert_empty @bram.reload.bond_list_items

    # Add bonds (including one with a blank description)
    patch character_bonds_path(@bram), params: {
      character: {
        character_bonds_attributes: {
          "0" => { name: "Fixer Rook", description: "Owes Fixer Rook" },
          "1" => { name: "Quiet Contact", description: "   " }
        }
      }
    }
    assert_redirected_to character_path(@bram)
    assert_equal [ "Fixer Rook", "Quiet Contact" ], @bram.reload.bond_list_items
    assert_equal [ "Owes Fixer Rook.", nil ], @bram.character_bonds.pluck(:description)

    # Validation error (> 300 chars description) returns 422 and preserves unsaved rows
    bond = @bram.character_bonds.first!
    patch character_bonds_path(@bram), params: {
      character: {
        character_bonds_attributes: {
          "0" => { id: bond.id, name: bond.name, description: bond.description, _destroy: "1" },
          "1" => { name: "Too Long", description: "x" * 301 }
        }
      }
    }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Character bonds description is too long/
    assert_equal [ "Fixer Rook", "Quiet Contact" ], @bram.reload.bond_list_items

    # Another party player cannot edit Bram's bonds
    sign_in_as(@bob)
    get edit_character_bonds_path(@bram)
    assert_redirected_to character_path(@bram)
    patch character_bonds_path(@bram), params: {
      character: { character_bonds_attributes: { "0" => { name: "Hacked", description: "Hacked bond" } } }
    }
    assert_redirected_to character_path(@bram)
    assert_equal [ "Fixer Rook", "Quiet Contact" ], @bram.reload.bond_list_items

    # GM can edit any character's bonds in the party
    sign_in_as(@gm)
    patch character_bonds_path(@lyra), params: {
      character: { character_bonds_attributes: { "0" => { name: "Bram", description: "Allied with Bram" } } }
    }
    assert_redirected_to character_path(@lyra)
    assert_equal [ "Bram" ], @lyra.reload.bond_list_items

    # Outsider gets 404
    sign_in_as(@outsider)
    get edit_character_bonds_path(@bram)
    assert_response :not_found
    patch character_bonds_path(@bram), params: {
      character: { character_bonds_attributes: { "0" => { name: "Intruder", description: "Intruder bond" } } }
    }
    assert_response :not_found
  end

  test "owner and GM can view bond modal and adjust values between 0 and Max CTL while other players see read-only modal and outsiders get 404" do
    @bram.installed_cyberware.add_catalog_item!("cybereyes")
    @bram.installed_cyberware.items.reset
    assert_equal 8, @bram.max_stat("control")

    sign_in_as(@alice)
    patch character_bonds_path(@bram), params: {
      character: {
        character_bonds_attributes: {
          "0" => { name: "Fixer Rook", description: "Owes Fixer Rook" },
          "1" => { name: "Silent Partner", description: "" }
        }
      }
    }
    assert_redirected_to character_path(@bram)

    bond, blank_desc_bond = @bram.character_bonds.to_a
    assert_equal [ 8, 8 ], [ bond.value, bond.value_max ]

    # Character View shows compact clickable list without inline stepper UI or Max
    get character_path(@bram)
    assert_response :success
    assert_select "#bonds_character_#{@bram.id}" do
      assert_select "a[href='#{character_bond_path(@bram, bond)}'][data-turbo-frame='item_editor_frame']" do
        assert_select "p[data-bond-name].font-bold.truncate", text: "Fixer Rook"
        assert_select "p[data-bond-description].truncate", text: "Owes Fixer Rook."
        assert_select "[data-bond-current]", text: "8"
      end
      assert_select "a[href='#{character_bond_path(@bram, blank_desc_bond)}'][data-turbo-frame='item_editor_frame']" do
        assert_select "p[data-bond-name].font-bold.truncate", text: "Silent Partner"
        assert_select "[data-bond-description]", count: 0
        assert_select "[data-bond-current]", text: "8"
      end
      assert_select "[data-bond-max]", count: 0
      assert_select "ul button", count: 0
    end

    # Bond detail modal uses non-full-height modal-dialog-auto with stepper UI, Max N, and description
    get character_bond_path(@bram, bond), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame .modal-dialog.modal-dialog-auto" do
      assert_select "h2", text: "Fixer Rook"
      assert_select "[data-bond-current]", text: "8"
      assert_select "[data-bond-max]", text: "Max 8"
      assert_select "[data-bond-description]", text: "Owes Fixer Rook."
      assert_select "form[data-keep-dialog-open='true'] button[aria-label='Decrease value for Fixer Rook']:not([disabled])"
      assert_select "form[data-keep-dialog-open='true'] button[aria-label='Increase value for Fixer Rook'][disabled]"
    end
    assert_select "turbo-frame#item_editor_frame", text: /Max Bond/, count: 0

    # Blank description omits Description section inside modal
    get character_bond_path(@bram, blank_desc_bond), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame .modal-dialog.modal-dialog-auto" do
      assert_select "h2", text: "Silent Partner"
      assert_select "[data-bond-description]", count: 0
    end

    # Turbo-Frame PATCH re-renders the modal with updated value
    patch character_bond_value_path(@bram, bond), params: { delta: -1 }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_equal 7, bond.reload.value
    assert_select "turbo-frame#item_editor_frame .modal-dialog.modal-dialog-auto" do
      assert_select "[data-bond-current]", text: "7"
      assert_select "button[aria-label='Decrease value for Fixer Rook']:not([disabled])"
      assert_select "button[aria-label='Increase value for Fixer Rook']:not([disabled])"
    end

    patch character_bond_value_path(@bram, bond), params: { delta: -99 }
    assert_redirected_to character_path(@bram)
    assert_equal 0, bond.reload.value

    get character_bond_path(@bram, bond), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_select "turbo-frame#item_editor_frame" do
      assert_select "[data-bond-current]", text: "0"
      assert_select "button[aria-label='Decrease value for Fixer Rook'][disabled]"
      assert_select "button[aria-label='Increase value for Fixer Rook']:not([disabled])"
    end

    patch character_bond_value_path(@bram, bond), params: { delta: 99 }
    assert_equal 8, bond.reload.value

    # Other party player sees read-only modal with value, Max N, and description without stepper buttons
    sign_in_as(@bob)
    get character_bond_path(@bram, bond), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "turbo-frame#item_editor_frame .modal-dialog.modal-dialog-auto" do
      assert_select "[data-bond-current]", text: "8"
      assert_select "[data-bond-max]", text: "Max 8"
      assert_select "[data-bond-description]", text: "Owes Fixer Rook."
      assert_select "button[aria-label*='value']", count: 0
    end

    patch character_bond_value_path(@bram, bond), params: { delta: -1 }
    assert_redirected_to character_path(@bram)
    assert_equal 8, bond.reload.value

    # GM can adjust any character's bond value
    sign_in_as(@gm)
    patch character_bond_value_path(@bram, bond), params: { delta: -2 }
    assert_redirected_to character_path(@bram)
    assert_equal 6, bond.reload.value

    # Outsider gets 404
    sign_in_as(@outsider)
    get character_bond_path(@bram, bond), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :not_found
    patch character_bond_value_path(@bram, bond), params: { delta: -1 }
    assert_response :not_found
    assert_equal 6, bond.reload.value
  end
end
