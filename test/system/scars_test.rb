require "application_system_test_case"

class ScarsTest < ApplicationSystemTestCase
  setup do
    @user = users(:alice)
    @bram = characters(:bram)
  end

  test "character sheet Scars section logs recovered wounds and strains with only stat gains" do
    @bram.update!(stamina_max: 1, stamina: 1, control_base: 18, control_max: 18, control: 18)
    @bram.add_condition!(:wound, value: 6, source: "cutting")
    @bram.add_condition!(:strain, value: 4)

    sign_in_as(@user)
    visit character_path(@bram)

    within("##{dom_id(@bram, :scars)}") do
      assert_selector "h2", text: /Scars/i
      assert_text "None yet."
    end

    click_link "Healing"
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      find("label", text: /Recovery/).click
      find("label", text: /Weeks/).click
      5.times { find("button[aria-label='Increase duration']").click }
      click_button "Apply"

      assert_selector "h2", text: "Recovery Results"
      assert_text "Cutting: Severed muscle"
      assert_text "Stress: Synaptic shock"
      click_button "Done"
    end

    assert_no_selector "dialog#item_editor_dialog[open]"

    within("##{dom_id(@bram, :scars)}") do
      assert_text(/Cutting: Severed muscle \(\+\d+ Stamina\)/)
      assert_text "Stress: Synaptic shock"
      assert_no_selector ".badge"
      assert_no_text "Major"
      assert_no_text "Serious"
      assert_no_text "→"
    end
  end

  test "traits, bonds, and scars sections cap height at 18rem and scroll on overflow" do
    12.times do |idx|
      @bram.scars.create!(
        condition_kind: "wound",
        condition_source: "gunshot",
        description: "Gunshot: Scar #{idx + 1}"
      )
    end

    sign_in_as(@user)
    visit character_path(@bram)

    metrics = evaluate_script(<<~JS)
      ["Traits", "Bonds", "Scars"].map((section) => {
        const container = document.querySelector(`section[aria-label="${section}"] > div`);
        const style = getComputedStyle(container);
        return {
          section,
          maxHeight: style.maxHeight,
          overflowY: style.overflowY,
          scrollHeight: container.scrollHeight,
          clientHeight: container.clientHeight
        };
      })
    JS

    metrics.each do |entry|
      assert_equal "288px", entry["maxHeight"]
      assert_equal "auto", entry["overflowY"]
    end

    scars_entry = metrics.find { |entry| entry["section"] == "Scars" }
    assert_operator scars_entry["scrollHeight"], :>, scars_entry["clientHeight"]
  end
end
