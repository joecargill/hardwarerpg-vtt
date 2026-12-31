require "test_helper"

class CharacterCreationFlowTest < ActionDispatch::IntegrationTest
  DEFAULT_TRAIT_PARAMS = {
    background: "street_kid",
    age: 25,
    physique: "Towering",
    skin: "Scarred",
    hair: "Wispy",
    face: "Broken",
    speech: "Precise",
    clothing: "Antique",
    virtue: "Serene",
    vice: "Vengeful"
  }.freeze

  setup do
    @party = parties(:iron_lanterns)
    @alice = users(:alice)
    @bob = users(:bob)
    @gm = users(:gm)
    @outsider = users(:outsider)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
    @pip = characters(:pip)
  end

  test "party page + Add Character menu offers blank and generated creation links" do
    sign_in_as(@alice)
    get party_path(@party)
    assert_response :success

    assert_select "[data-section-toggle-key-value='party-#{@party.id}-members'] details" do
      assert_select "summary.btn.btn-primary.btn-sm", text: "+ Character"
      assert_select "a[href='#{new_party_character_path(@party)}']", text: /Blank Character/
      assert_select "a[href='#{new_party_character_path(@party, mode: "generated")}']", text: /Generated Character/
    end
  end

  test "blank character creation page renders empty editable fields with per-field roll buttons" do
    sign_in_as(@alice)
    get new_party_character_path(@party)
    assert_response :success

    assert_select "h1", text: "New Character"
    assert_select "button[data-action='click->character-form#rollAll']", text: /Roll All/
    assert_select "input[name='character[name]'][required]"
    assert_select "input[name='character[body_base]'][required][min='3'][max='18']"
    assert_select "input[name='character[agility_base]'][required][min='3'][max='18']"
    assert_select "input[name='character[control_base]'][required][min='3'][max='18']"
    assert_select "input[name='character[stamina_max]'][required]"
    assert_select "input[name='character[gold]'][required]"
    assert_select "input[name='character[age]'][required]"
    assert_select "[data-controller='character-form'][data-character-form-backgrounds-value]"
    assert_select "select[name='character[background]'][required]" do
      assert_select "option", count: 4
      assert_select "option[value='corpo']", text: "Corpo"
      assert_select "option[value='street_kid']", text: "Street Kid"
      assert_select "option[value='nomad']", text: "Nomad"
    end
    assert_select "button[data-action='click->character-form#rollField'][data-field-key='background']"
    assert_select "[data-character-form-target='backgroundDescriptionWrapper'].hidden"
    assert_select "section [data-controller='nested-fields'][aria-label='Bonds']" do
      assert_select "h2", text: "Bonds"
      assert_select "button[data-action='click->nested-fields#add']", text: /Add Bond/
      assert_select "template[data-nested-fields-target='template']"
    end

    %w[ body_base agility_base control_base stamina_max gold age ].each do |field_key|
      assert_select "input[name='character[#{field_key}]']" do |inputs|
        assert_nil inputs.first["value"], "Expected #{field_key} to start blank"
      end
      assert_select "button[data-action='click->character-form#rollField'][data-field-key='#{field_key}']"
    end

    Character::Traits::TRAITS.each do |trait|
      assert_select "input[name='character[#{trait}]'][required][list='trait_options_#{trait}']"
      assert_select "datalist#trait_options_#{trait} option", count: 10
      assert_select "button[data-action='click->character-form#rollField'][data-field-key='#{trait}']"
    end
  end

  test "generated character creation page pre-fills rolled stats, creds, age, and traits with empty name" do
    sign_in_as(@alice)
    get new_party_character_path(@party), params: { mode: "generated" }
    assert_response :success

    name_input = css_select("input[name='character[name]']").first
    assert_nil name_input["value"]

    %w[ body_base agility_base control_base ].each do |attr|
      val = css_select("input[name='character[#{attr}]']").first["value"].to_i
      assert_includes 3..18, val
    end

    stamina_val = css_select("input[name='character[stamina_max]']").first["value"].to_i
    assert_includes 1..6, stamina_val

    creds_val = css_select("input[name='character[gold]']").first["value"].to_i
    assert_includes 60..360, creds_val
    assert_equal 0, creds_val % 20

    age_val = css_select("input[name='character[age]']").first["value"].to_i
    assert_includes 12..50, age_val

    selected_bg = css_select("select[name='character[background]'] option[selected]").first["value"]
    assert_includes Background.keys, selected_bg
    assert_select "[data-character-form-target='backgroundDescriptionWrapper']:not(.hidden) [data-character-form-target='backgroundDescription']",
      text: Background.find!(selected_bg).description

    Character::Traits::TRAITS.each do |trait|
      trait_val = css_select("input[name='character[#{trait}]']").first["value"]
      assert_includes Character::Traits::TRAIT_TABLES[trait], trait_val
    end
  end

  test "creating a character persists edited stats, creds, age, traits, and bond with empty inventory" do
    sign_in_as(@alice)

    assert_difference -> { @party.characters.count }, 1 do
      post party_characters_path(@party), params: {
        character: {
          name: "Kira Vance",
          background: "nomad",
          body_base: 14,
          agility_base: 16,
          control_base: 11,
          stamina_max: 5,
          gold: 240,
          age: 27,
          physique: "Lanky",
          skin: "Tattooed",
          hair: "Braided",
          face: "Sharp",
          speech: "Precise",
          clothing: "Frayed",
          virtue: "Cautious",
          vice: "Nervous",
          character_bonds_attributes: {
            "0" => { name: "Fixer Rook", description: "Owes a favor to Fixer Rook." },
            "1" => { name: "   ", description: "   " }
          }
        }
      }
    end

    kira = @party.characters.find_by!(name: "Kira Vance")
    assert_redirected_to character_path(kira)
    assert_equal @alice, kira.user
    assert_equal 14, kira.body
    assert_equal 14, kira.body_base
    assert_equal 14, kira.body_max
    assert_equal 16, kira.agility
    assert_equal 16, kira.agility_base
    assert_equal 16, kira.agility_max
    assert_equal 11, kira.control
    assert_equal 11, kira.control_base
    assert_equal 11, kira.control_max
    assert_equal 5, kira.stamina
    assert_equal 5, kira.stamina_max
    assert_equal 240, kira.gold
    assert_equal 27, kira.age
    assert_equal "nomad", kira.background
    assert_equal "Nomad", kira.background_name
    assert_equal "Lanky", kira.physique
    assert_equal [ "Fixer Rook" ], kira.bond_list_items
    assert_equal 0, kira.pack.items.active.count
    assert_equal 0, kira.installed_cyberware.items.active.count

    follow_redirect!
    assert_response :success
    assert_select "#subtitle_character_#{kira.id}" do
      assert_select "details[data-controller='popover'][data-character-background] summary", text: "Nomad"
      assert_select "details[data-controller='popover'] [data-popover-target='panel']", text: /#{Regexp.escape(Background.find!("nomad").description)}/
      assert_select "a[href='#{party_path(@party)}']", text: @party.name
    end
    assert_select "section#traits_character_#{kira.id}.panel-module" do
      assert_select "h2.panel-module-title", text: "Traits"
      assert_select "p", text: "27 years old. Has a lanky physique, tattooed skin, and braided hair. Face is sharp, speech is precise. Wears frayed clothing. Cautious, but nervous."
      assert_select "p strong", count: 9
    end
    kira_bond = kira.character_bonds.first!
    assert_select "section#bonds_character_#{kira.id}.panel-module" do
      assert_select "h2.panel-module-title", text: "Bonds"
      assert_select "ul li a[href='#{character_bond_path(kira, kira_bond)}'][data-turbo-frame='item_editor_frame']" do
        assert_select "p[data-bond-name].font-bold.truncate", text: "Fixer Rook"
        assert_select "p[data-bond-description].truncate", text: "Owes a favor to Fixer Rook."
        assert_select "[data-bond-current]", text: "11"
        assert_select "[data-bond-max]", count: 0
        assert_select "button", count: 0
      end
    end
    assert_select "section#scars_character_#{kira.id}.panel-module" do
      assert_select "h2.panel-module-title", text: "Scars"
    end
  end

  test "GM creating a character leaves it unassigned" do
    sign_in_as(@gm)

    assert_difference -> { @party.characters.count }, 1 do
      post party_characters_path(@party), params: {
        character: DEFAULT_TRAIT_PARAMS.merge(
          name: "Mateo Silva",
          body_base: 12,
          agility_base: 10,
          control_base: 13,
          stamina_max: 4,
          gold: 120
        )
      }
    end

    mateo = @party.characters.find_by!(name: "Mateo Silva")
    assert mateo.unassigned?
  end

  test "invalid character creation re-renders form with 422, single field errors, and preserved input" do
    sign_in_as(@alice)

    assert_no_difference -> { @party.characters.count } do
      post party_characters_path(@party), params: {
        character: {
          name: "   ",
          body_base: "",
          agility_base: 15,
          control_base: 12,
          stamina_max: 4,
          gold: 100,
          age: 29,
          background: "corpo"
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Name can't be blank/
    assert_select "[role='alert']", text: /Base BOD is not a number/
    assert_select "[role='alert']", text: /Body max/, count: 0
    assert_select "input[name='character[agility_base]'][value='15']"
    assert_select "input[name='character[age]'][value='29']"
    assert_select "select[name='character[background]'] option[value='corpo'][selected]"
  end

  test "invalid character creation preserves unsaved bond rows" do
    sign_in_as(@alice)

    assert_no_difference -> { @party.characters.count } do
      post party_characters_path(@party), params: {
        character: {
          name: "   ",
          body_base: 12,
          agility_base: 12,
          control_base: 12,
          stamina_max: 4,
          gold: 100,
          character_bonds_attributes: {
            "0" => { name: "Unsaved Bond", description: "Unsaved bond survives error." }
          }
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select "input[value='Unsaved Bond']"
    assert_select "textarea", text: /Unsaved bond survives error\./
  end

  test "Character View shows Edit link only to character owner and GM, and renders trait summary and empty Bonds" do
    sign_in_as(@alice)
    get character_path(@bram)
    assert_response :success
    assert_select "header a[href='#{edit_character_path(@bram)}'][aria-label='Edit #{@bram.name}'][title='Edit #{@bram.name}'] svg"
    assert_select "#header_actions_character_#{@bram.id} a[href='#{edit_character_path(@bram)}']", count: 0
    assert_select "#traits_character_#{@bram.id} a[href='#{edit_character_traits_path(@bram)}'][aria-label='Edit Traits']"
    assert_select "#bonds_character_#{@bram.id} a[href='#{edit_character_bonds_path(@bram)}'][aria-label='Edit Bonds']"
    assert_select "#notes_character_#{@bram.id} a[href='#{edit_character_notes_path(@bram)}'][aria-label='Edit Notes']"
    assert_select "#scars_character_#{@bram.id} a", count: 0
    assert_select "#traits_character_#{@bram.id} p", text: /31 years old\. Has an athletic physique/
    assert_select "#bonds_character_#{@bram.id} p", text: "No bonds set."

    get character_path(@lyra)
    assert_response :success
    assert_select "header a[href='#{edit_character_path(@lyra)}']", count: 0
    assert_select "#traits_character_#{@lyra.id} a[href='#{edit_character_traits_path(@lyra)}']", count: 0
    assert_select "#bonds_character_#{@lyra.id} a[href='#{edit_character_bonds_path(@lyra)}']", count: 0
    assert_select "#notes_character_#{@lyra.id} a[href='#{edit_character_notes_path(@lyra)}']", count: 0

    get character_path(@pip)
    assert_response :success
    assert_select "header a[href='#{edit_character_path(@pip)}']", count: 0
    assert_select "#traits_character_#{@pip.id} a[href='#{edit_character_traits_path(@pip)}']", count: 0
    assert_select "#bonds_character_#{@pip.id} a[href='#{edit_character_bonds_path(@pip)}']", count: 0
    assert_select "#notes_character_#{@pip.id} a[href='#{edit_character_notes_path(@pip)}']", count: 0

    sign_in_as(@gm)
    get character_path(@lyra)
    assert_response :success
    assert_select "header a[href='#{edit_character_path(@lyra)}'][aria-label='Edit #{@lyra.name}'][title='Edit #{@lyra.name}'] svg"
    assert_select "#header_actions_character_#{@lyra.id} a[href='#{edit_character_path(@lyra)}']", count: 0
    assert_select "#traits_character_#{@lyra.id} a[href='#{edit_character_traits_path(@lyra)}'][aria-label='Edit Traits']"
    assert_select "#bonds_character_#{@lyra.id} a[href='#{edit_character_bonds_path(@lyra)}'][aria-label='Edit Bonds']"
    assert_select "#notes_character_#{@lyra.id} a[href='#{edit_character_notes_path(@lyra)}'][aria-label='Edit Notes']"
  end

  test "owner and GM can edit character profile and stats while other players and outsiders cannot" do
    @bram.installed_cyberware.add_catalog_item!("cybereyes")
    @bram.update!(body: 10, control: 7)

    # Owner edits Bram: raise undamaged agility (11 -> 14), raise damaged body (10/14 -> 10/16), raise control (7/8 -> 7/10), lower stamina (5/5 -> 3/3)
    initial_bram_gold = @bram.gold
    initial_bram_physique = @bram.physique
    sign_in_as(@alice)
    get edit_character_path(@bram)
    assert_response :success
    assert_select "h1", text: "Edit Character"
    assert_select "h2", text: "Attributes"
    assert_select "h2", text: "Attributes & Resources", count: 0
    assert_select "h2", text: "Character Traits", count: 0
    assert_select "h2", text: "Bonds", count: 0
    assert_select "input[name='character[body_base]'][required][min='3'][max='18']"
    assert_select "input[name='character[agility_base]'][required][min='3'][max='18']"
    assert_select "input[name='character[control_base]'][required][min='3'][max='18']"
    assert_select "select[name='character[background]'][required] option[value='#{@bram.background}'][selected]"
    assert_select "[data-character-form-target='backgroundDescriptionWrapper']:not(.hidden) [data-character-form-target='backgroundDescription']",
      text: @bram.background_description
    assert_select "button[data-action='click->character-form#rollAll']", count: 0
    assert_select "input[name='character[gold]']", count: 0
    assert_select "input[name='character[physique]']", count: 0
    assert_select "p", text: /reduces Max CTL/, count: 0

    patch character_path(@bram), params: {
      character: {
        name: "Bramwell",
        background: "nomad",
        body_base: 16,
        agility_base: 14,
        control_base: 11,
        stamina_max: 3,
        gold: 99,
        age: 34,
        physique: "Brawny",
        character_traits_attributes: {
          "0" => { value: "Ignored custom trait." }
        },
        character_bonds_attributes: {
          "0" => { description: "Sworn to protect Lyra." }
        }
      }
    }

    assert_redirected_to character_path(@bram)
    @bram.reload
    assert_equal "Bramwell", @bram.name
    assert_equal "nomad", @bram.background
    assert_equal 16, @bram.body_base
    assert_equal 16, @bram.body_max
    assert_equal 10, @bram.body
    assert_equal 14, @bram.agility_base
    assert_equal 14, @bram.agility_max
    assert_equal 14, @bram.agility
    assert_equal 11, @bram.control_base
    assert_equal 11, @bram.control_max
    assert_equal 10, @bram.max_stat("control")
    assert_equal 7, @bram.control
    assert_equal 3, @bram.stamina_max
    assert_equal 3, @bram.stamina
    assert_equal initial_bram_gold, @bram.gold
    assert_equal 34, @bram.age
    assert_equal initial_bram_physique, @bram.physique
    assert_empty @bram.custom_trait_list_items
    assert_empty @bram.bond_list_items

    # Invalid edit returns 422 without corrupting stored max/current stats
    patch character_path(@bram), params: {
      character: {
        name: "Bramwell",
        background: "unknown_bg",
        body_base: "",
        agility_base: 14,
        control_base: 11,
        stamina_max: 3,
        gold: 99
      }
    }
    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Base BOD is not a number/
    assert_select "[role='alert']", text: /Background is not included in the list/
    assert_equal 16, @bram.reload.body_max
    assert_equal "nomad", @bram.background

    # Another player cannot edit Bram or unassigned Pip
    sign_in_as(@bob)
    get edit_character_path(@bram)
    assert_redirected_to character_path(@bram)

    patch character_path(@bram), params: { character: { name: "Hacked" } }
    assert_redirected_to character_path(@bram)
    assert_equal "Bramwell", @bram.reload.name

    get edit_character_path(@pip)
    assert_redirected_to character_path(@pip)

    # GM can edit any character in the party (gold remains ignored)
    initial_lyra_gold = @lyra.gold
    sign_in_as(@gm)
    get edit_character_path(@lyra)
    assert_response :success
    assert_select "input[name='character[gold]']", count: 0
    patch character_path(@lyra), params: { character: { name: "Lyra Prime", gold: 55 } }
    assert_redirected_to character_path(@lyra)
    assert_equal "Lyra Prime", @lyra.reload.name
    assert_equal initial_lyra_gold, @lyra.gold

    # Outsider gets 404
    sign_in_as(@outsider)
    get edit_character_path(@bram)
    assert_response :not_found
    patch character_path(@bram), params: { character: { name: "Intruder" } }
    assert_response :not_found
  end

  test "character creation and editing enforce 3d6 base attribute bounds (3..18)" do
    sign_in_as(@alice)

    # Creation accepts boundary values 3 and 18
    assert_difference -> { @party.characters.count }, 1 do
      post party_characters_path(@party), params: {
        character: DEFAULT_TRAIT_PARAMS.merge(
          name: "Boundary MinMax",
          body_base: 3,
          agility_base: 18,
          control_base: 3,
          stamina_max: 4,
          gold: 100
        )
      }
    end

    boundary_char = @party.characters.find_by!(name: "Boundary MinMax")
    assert_redirected_to character_path(boundary_char)
    assert_equal 3, boundary_char.body_base
    assert_equal 18, boundary_char.agility_base
    assert_equal 3, boundary_char.control_base

    # Creation rejects 2 and 19 with 422 and single field errors
    [
      [ 2, "must be greater than or equal to 3" ],
      [ 19, "must be less than or equal to 18" ]
    ].each do |invalid_val, expected_msg|
      assert_no_difference -> { @party.characters.count } do
        post party_characters_path(@party), params: {
          character: {
            name: "Out Of Bounds",
            body_base: invalid_val,
            agility_base: invalid_val,
            control_base: invalid_val,
            stamina_max: 4,
            gold: 100
          }
        }
      end

      assert_response :unprocessable_entity
      assert_select "[role='alert']", text: /Base BOD #{expected_msg}/
      assert_select "[role='alert']", text: /Base AGL #{expected_msg}/
      assert_select "[role='alert']", text: /Base CTL #{expected_msg}/
      assert_select "[role='alert']", text: /max/, count: 0
    end

    # Editing accepts boundary values 3 and 18
    patch character_path(@bram), params: {
      character: {
        name: @bram.name,
        body_base: 3,
        agility_base: 18,
        control_base: 18,
        stamina_max: @bram.stamina_max,
        gold: @bram.gold
      }
    }
    assert_redirected_to character_path(@bram)
    @bram.reload
    assert_equal 3, @bram.body_base
    assert_equal 18, @bram.agility_base
    assert_equal 18, @bram.control_base

    # Editing rejects 2 and 19 without corrupting stored max/current stats
    [
      [ 2, "must be greater than or equal to 3" ],
      [ 19, "must be less than or equal to 18" ]
    ].each do |invalid_val, expected_msg|
      patch character_path(@bram), params: {
        character: {
          name: @bram.name,
          body_base: invalid_val,
          agility_base: invalid_val,
          control_base: invalid_val,
          stamina_max: @bram.stamina_max,
          gold: @bram.gold
        }
      }
      assert_response :unprocessable_entity
      assert_select "[role='alert']", text: /Base BOD #{expected_msg}/
      assert_select "[role='alert']", text: /Base AGL #{expected_msg}/
      assert_select "[role='alert']", text: /Base CTL #{expected_msg}/
      @bram.reload
      assert_equal 3, @bram.body_max
      assert_equal 18, @bram.agility_max
      assert_equal 18, @bram.control_max
    end
  end

  test "creating a character requires age and all 8 default traits" do
    sign_in_as(@alice)

    assert_no_difference -> { @party.characters.count } do
      post party_characters_path(@party), params: {
        character: {
          name: "Missing Traits",
          body_base: 10,
          agility_base: 12,
          control_base: 14,
          stamina_max: 4,
          gold: 100
        }
      }
    end

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Age can't be blank/
    assert_select "[role='alert']", text: /Background can't be blank/
    assert_select "[role='alert']", text: /Physique can't be blank/
  end

  test "creating a character with custom traits ignores blank rows and renders them value-only on show" do
    sign_in_as(@alice)

    assert_difference -> { CharacterTrait.count }, 2 do
      post party_characters_path(@party), params: {
        character: DEFAULT_TRAIT_PARAMS.merge(
          name: "Nova Chen",
          body_base: 10,
          agility_base: 12,
          control_base: 14,
          stamina_max: 4,
          gold: 100,
          character_traits_attributes: {
            "0" => { value: "" },
            "1" => { label: "Origin", value: "Orbital Dock 7" },
            "2" => { value: "Hums in zero-G." }
          }
        )
      }
    end

    nova = @party.characters.find_by!(name: "Nova Chen")
    assert_equal [ [ "Custom", "Orbital Dock 7." ], [ "Custom", "Hums in zero-G." ] ],
      nova.character_traits.pluck(:label, :value)
    assert_redirected_to character_path(nova)
    follow_redirect!
    assert_response :success

    assert_select "section#traits_character_#{nova.id}" do
      assert_select "p", text: /25 years old\. Has a towering physique/
      assert_select "ul li", text: "Orbital Dock 7."
      assert_select "ul li", text: "Hums in zero-G."
    end
  end

  test "invalid character creation preserves unsaved custom trait rows and validates value length" do
    sign_in_as(@alice)

    assert_no_difference -> { CharacterTrait.count } do
      post party_characters_path(@party), params: {
        character: DEFAULT_TRAIT_PARAMS.merge(
          name: "   ",
          body_base: 10,
          agility_base: 12,
          control_base: 14,
          stamina_max: 4,
          gold: 100,
          character_traits_attributes: {
            "0" => { value: "Orbital Dock 7" },
            "1" => { value: "x" * 81 }
          }
        )
      }
    end

    assert_response :unprocessable_entity
    assert_select "[role='alert']", text: /Character traits value is too long/
    assert_select "input[value='Orbital Dock 7']"
  end

  test "editing traits modal updates d10 traits and adds, edits, and removes custom traits" do
    origin = @bram.character_traits.create!(value: "Dock 4")
    scar = @bram.character_traits.create!(value: "Left cheek")
    sign_in_as(@alice)

    get edit_character_traits_path(@bram), headers: { "Turbo-Frame" => "item_editor_frame" }
    assert_response :success
    assert_select "h2", text: "Edit Traits"
    assert_select "h3", text: "Custom Traits"
    assert_select "button", text: /Add Trait/

    patch character_traits_path(@bram), params: {
      character: {
        physique: "Brawny",
        character_traits_attributes: {
          "0" => { id: origin.id, value: "Dock 9", _destroy: "0" },
          "1" => { id: scar.id, value: scar.value, _destroy: "1" },
          "2" => { value: "Brick", _destroy: "0" }
        }
      }
    }

    assert_redirected_to character_path(@bram)
    assert_equal "Brawny", @bram.reload.physique
    assert_equal [ [ "Custom", "Dock 9." ], [ "Custom", "Brick." ] ],
      @bram.character_traits.reload.pluck(:label, :value)
  end
end
