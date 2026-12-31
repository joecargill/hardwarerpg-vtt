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

    # Add bonds
    patch character_bonds_path(@bram), params: {
      character: {
        character_bonds_attributes: {
          "0" => { description: "Owes Fixer Rook" }
        }
      }
    }
    assert_redirected_to character_path(@bram)
    assert_equal [ "Owes Fixer Rook." ], @bram.reload.bond_list_items

    # Validation error (> 300 chars) returns 422 and preserves unsaved rows
    bond = @bram.character_bonds.first!
    patch character_bonds_path(@bram), params: {
      character: {
        character_bonds_attributes: {
          "0" => { id: bond.id, description: bond.description, _destroy: "1" },
          "1" => { description: "x" * 301 }
        }
      }
    }, headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Character bonds description is too long/
    assert_equal [ "Owes Fixer Rook." ], @bram.reload.bond_list_items

    # Another party player cannot edit Bram's bonds
    sign_in_as(@bob)
    get edit_character_bonds_path(@bram)
    assert_redirected_to character_path(@bram)
    patch character_bonds_path(@bram), params: {
      character: { character_bonds_attributes: { "0" => { description: "Hacked bond" } } }
    }
    assert_redirected_to character_path(@bram)
    assert_equal [ "Owes Fixer Rook." ], @bram.reload.bond_list_items

    # GM can edit any character's bonds in the party
    sign_in_as(@gm)
    patch character_bonds_path(@lyra), params: {
      character: { character_bonds_attributes: { "0" => { description: "Allied with Bram" } } }
    }
    assert_redirected_to character_path(@lyra)
    assert_equal [ "Allied with Bram." ], @lyra.reload.bond_list_items

    # Outsider gets 404
    sign_in_as(@outsider)
    get edit_character_bonds_path(@bram)
    assert_response :not_found
    patch character_bonds_path(@bram), params: {
      character: { character_bonds_attributes: { "0" => { description: "Intruder bond" } } }
    }
    assert_response :not_found
  end

  test "owner and GM can adjust bond values between 0 and Max CTL while other players see read-only values and outsiders get 404" do
    @bram.installed_cyberware.add_catalog_item!("cybereyes")
    @bram.installed_cyberware.items.reset
    assert_equal 8, @bram.max_stat("control")

    sign_in_as(@alice)
    patch character_bonds_path(@bram), params: {
      character: {
        character_bonds_attributes: {
          "0" => { description: "Owes Fixer Rook" }
        }
      }
    }
    assert_redirected_to character_path(@bram)

    bond = @bram.character_bonds.first!
    assert_equal 8, bond.value
    assert_equal 8, bond.value_max

    get character_path(@bram)
    assert_response :success
    assert_select "#character_bond_#{bond.id}" do
      assert_select "[data-bond-current]", text: "8"
      assert_select "[data-bond-max]", text: "Max 8"
      assert_select "button[aria-label='Decrease value for #{bond.description}']:not([disabled])"
      assert_select "button[aria-label='Increase value for #{bond.description}'][disabled]"
    end
    assert_select "#bonds_character_#{@bram.id}", text: /Max Bond/, count: 0

    patch character_bond_value_path(@bram, bond), params: { delta: -1 }
    assert_redirected_to character_path(@bram)
    assert_equal 7, bond.reload.value

    get character_path(@bram)
    assert_select "#character_bond_#{bond.id}" do
      assert_select "[data-bond-current]", text: "7"
      assert_select "button[aria-label='Decrease value for #{bond.description}']:not([disabled])"
      assert_select "button[aria-label='Increase value for #{bond.description}']:not([disabled])"
    end

    patch character_bond_value_path(@bram, bond), params: { delta: -99 }
    assert_equal 0, bond.reload.value

    get character_path(@bram)
    assert_select "#character_bond_#{bond.id}" do
      assert_select "[data-bond-current]", text: "0"
      assert_select "button[aria-label='Decrease value for #{bond.description}'][disabled]"
      assert_select "button[aria-label='Increase value for #{bond.description}']:not([disabled])"
    end

    patch character_bond_value_path(@bram, bond), params: { delta: 99 }
    assert_equal 8, bond.reload.value

    # Other party player sees read-only value and Max without stepper buttons and cannot adjust
    sign_in_as(@bob)
    get character_path(@bram)
    assert_response :success
    assert_select "#character_bond_#{bond.id}" do
      assert_select "[data-bond-current]", text: "8"
      assert_select "[data-bond-max]", text: "Max 8"
      assert_select "button", count: 0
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
    patch character_bond_value_path(@bram, bond), params: { delta: -1 }
    assert_response :not_found
    assert_equal 6, bond.reload.value
  end
end
