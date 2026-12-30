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

    click_link "Recovery"
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      find("label", text: /Healing/).click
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
      assert_no_selector "ul"
      items = all("ol[role='list'] > li")
      assert_equal 2, items.size
      assert_match(/\A01\.\s*Stress: Synaptic shock\z/, items[0].text.strip)
      assert_match(/\A02\.\s*Cutting: Severed muscle \(\+\d+ Stamina\)\z/, items[1].text.strip)
      assert_no_selector ".badge"
      assert_no_text "Major"
      assert_no_text "Serious"
      assert_no_text "→"
    end
  end

  test "character sheet Scars section renders a numbered list in chronological order received" do
    @bram.scars.create!(
      condition_kind: "wound",
      condition_source: "gunshot",
      description: "Gunshot: Destroyed limb",
      created_at: 1.day.ago
    )
    @bram.scars.create!(
      condition_kind: "wound",
      condition_source: "cutting",
      description: "Cutting: Deep laceration",
      created_at: 3.days.ago
    )
    @bram.scars.create!(
      condition_kind: "strain",
      condition_source: "stress",
      description: "Stress: Burnout",
      created_at: 2.days.ago
    )

    sign_in_as(@user)
    visit character_path(@bram)

    within("##{dom_id(@bram, :scars)}") do
      items = all("ol[role='list'] > li")
      assert_equal 3, items.size
      assert_match(/\A01\.\s*Cutting: Deep laceration\z/, items[0].text.strip)
      assert_match(/\A02\.\s*Stress: Burnout\z/, items[1].text.strip)
      assert_match(/\A03\.\s*Gunshot: Destroyed limb\z/, items[2].text.strip)
    end
  end

  test "traits, bonds, scars, and cyberware sections show scroll fades only when scrollable" do
    @bram.update!(control_base: 18, control_max: 18, control: 18)
    8.times do |idx|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{idx + 1}",
        item_category: "cyberware"
      )
    end
    12.times do |idx|
      @bram.scars.create!(
        condition_kind: "wound",
        condition_source: "gunshot",
        description: "Gunshot: Scar #{idx + 1}"
      )
    end

    sign_in_as(@user)
    visit character_path(@bram)
    assert_selector 'section[aria-label="Scars"] [data-scroll-fade-target="content"][data-scroll-fade-bottom="true"]'
    assert_selector "#installed_cyberware_character_#{@bram.id} [data-scroll-fade-target='content'][data-scroll-fade-bottom='true']"

    metrics = evaluate_script(<<~JS)
      ["Traits", "Bonds", "Scars"].map((section) => {
        const container = document.querySelector(`section[aria-label="${section}"] [data-scroll-fade-target="content"]`);
        const style = getComputedStyle(container);
        return {
          section,
          maxHeight: style.maxHeight,
          overflowY: style.overflowY,
          scrollHeight: container.scrollHeight,
          clientHeight: container.clientHeight,
          fadeTop: container.dataset.scrollFadeTop || null,
          fadeBottom: container.dataset.scrollFadeBottom || null
        };
      })
    JS

    metrics.each do |entry|
      assert_equal "288px", entry["maxHeight"]
      assert_equal "auto", entry["overflowY"]
    end

    bonds_entry = metrics.find { |entry| entry["section"] == "Bonds" }
    assert_nil bonds_entry["fadeTop"]
    assert_nil bonds_entry["fadeBottom"]

    scars_entry = metrics.find { |entry| entry["section"] == "Scars" }
    assert_operator scars_entry["scrollHeight"], :>, scars_entry["clientHeight"]
    assert_nil scars_entry["fadeTop"]
    assert_equal "true", scars_entry["fadeBottom"]

    mid_fades = evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector('section[aria-label="Scars"] [data-scroll-fade-target="content"]');
        el.scrollTop = Math.floor((el.scrollHeight - el.clientHeight) / 2);
        el.dispatchEvent(new Event("scroll"));
        return { top: el.dataset.scrollFadeTop || null, bottom: el.dataset.scrollFadeBottom || null };
      })()
    JS
    assert_equal({ "top" => "true", "bottom" => "true" }, mid_fades)

    bottom_fades = evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector('section[aria-label="Scars"] [data-scroll-fade-target="content"]');
        el.scrollTop = el.scrollHeight;
        el.dispatchEvent(new Event("scroll"));
        return { top: el.dataset.scrollFadeTop || null, bottom: el.dataset.scrollFadeBottom || null };
      })()
    JS
    assert_equal({ "top" => "true", "bottom" => nil }, bottom_fades)

    cyberware_fades = evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector('#installed_cyberware_character_#{@bram.id} [data-scroll-fade-target="content"]');
        const initial = {
          scrollHeight: el.scrollHeight,
          clientHeight: el.clientHeight,
          top: el.dataset.scrollFadeTop || null,
          bottom: el.dataset.scrollFadeBottom || null
        };
        el.scrollTop = el.scrollHeight;
        el.dispatchEvent(new Event("scroll"));
        return {
          initial,
          afterScroll: {
            top: el.dataset.scrollFadeTop || null,
            bottom: el.dataset.scrollFadeBottom || null
          }
        };
      })()
    JS
    assert_operator cyberware_fades["initial"]["scrollHeight"], :>, cyberware_fades["initial"]["clientHeight"]
    assert_nil cyberware_fades["initial"]["top"]
    assert_equal "true", cyberware_fades["initial"]["bottom"]
    assert_equal({ "top" => "true", "bottom" => nil }, cyberware_fades["afterScroll"])
    assert_no_selector '[data-scroll-fade-target="toggleButton"]'
  end

  test "mobile view expands overflowing scars and cyberware (> 4 rows) with toggle button instead of scrolling" do
    @bram.update!(control_base: 18, control_max: 18, control: 18)
    8.times do |idx|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{idx + 1}",
        item_category: "cyberware"
      )
    end
    12.times do |idx|
      @bram.scars.create!(
        condition_kind: "wound",
        condition_source: "gunshot",
        description: "Gunshot: Scar #{idx + 1}"
      )
    end

    sign_in_as(@user)
    current_window.resize_to(390, 844)
    visit character_path(@bram)

    # 8 cyberware items = 4 rows in 2-column mobile grid: fits without overflow or toggle button
    assert_no_selector "#installed_cyberware_character_#{@bram.id} [data-scroll-fade-target='toggleButton']"

    # Adding 2 more cyberware items = 5 rows: overflows on mobile with bottom fade and Show more button
    2.times do |idx|
      @bram.installed_cyberware.add_item!(
        name: "Implant #{idx + 9}",
        item_category: "cyberware"
      )
    end
    visit character_path(@bram)

    cyberware_selector = "#installed_cyberware_character_#{@bram.id}"
    scars_selector = 'section[aria-label="Scars"]'

    assert_selector "#{cyberware_selector} [data-scroll-fade-target='toggleButton']", text: "Show more"
    assert_selector "#{scars_selector} [data-scroll-fade-target='toggleButton']", text: "Show more"

    initial_state = evaluate_script(<<~JS)
      [#{cyberware_selector.to_json}, #{scars_selector.to_json}].map((sel) => {
        const el = document.querySelector(`${sel} [data-scroll-fade-target="content"]`);
        const wrapper = document.querySelector(`${sel} [data-scroll-fade-target="toggleWrapper"]`);
        const wrapperStyle = getComputedStyle(wrapper);
        return {
          sel,
          overflowY: getComputedStyle(el).overflowY,
          scrollHeight: el.scrollHeight,
          clientHeight: el.clientHeight,
          expanded: wrapper.dataset.overflowExpanded || null,
          position: wrapperStyle.position,
          backgroundImage: wrapperStyle.backgroundImage,
          borderTopWidth: wrapperStyle.borderTopWidth
        };
      })
    JS
    initial_state.each do |entry|
      assert_equal "hidden", entry["overflowY"]
      assert_operator entry["scrollHeight"], :>, entry["clientHeight"]
      assert_equal "false", entry["expanded"]
      assert_equal "absolute", entry["position"]
      assert_includes entry["backgroundImage"], "linear-gradient"
    end
    cyberware_initial = initial_state.find { |entry| entry["sel"] == cyberware_selector }
    scars_initial = initial_state.find { |entry| entry["sel"] == scars_selector }
    assert_equal "0px", cyberware_initial["borderTopWidth"]

    find("#{cyberware_selector} [data-scroll-fade-target='toggleButton']").click
    assert_selector "#{cyberware_selector} [data-scroll-fade-target='toggleButton'][aria-expanded='true']", text: "Show less"
    cyberware_expanded = evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector('#{cyberware_selector} [data-scroll-fade-target="content"]');
        const wrapper = document.querySelector('#{cyberware_selector} [data-scroll-fade-target="toggleWrapper"]');
        const wrapperStyle = getComputedStyle(wrapper);
        return {
          maxHeight: getComputedStyle(el).maxHeight,
          scrollHeight: el.scrollHeight,
          clientHeight: el.clientHeight,
          expanded: wrapper.dataset.overflowExpanded || null,
          position: wrapperStyle.position,
          backgroundImage: wrapperStyle.backgroundImage
        };
      })()
    JS
    assert_equal "none", cyberware_expanded["maxHeight"]
    assert_operator cyberware_expanded["clientHeight"], :>=, cyberware_expanded["scrollHeight"]
    assert_operator cyberware_expanded["clientHeight"], :>, cyberware_initial["clientHeight"]
    assert_equal "true", cyberware_expanded["expanded"]
    assert_equal "static", cyberware_expanded["position"]
    assert_equal "none", cyberware_expanded["backgroundImage"]

    find("#{cyberware_selector} [data-scroll-fade-target='toggleButton']").click
    assert_selector "#{cyberware_selector} [data-scroll-fade-target='toggleButton'][aria-expanded='false']", text: "Show more"
    cyberware_recollapsed = evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector('#{cyberware_selector} [data-scroll-fade-target="content"]');
        const wrapper = document.querySelector('#{cyberware_selector} [data-scroll-fade-target="toggleWrapper"]');
        return {
          scrollHeight: el.scrollHeight,
          clientHeight: el.clientHeight,
          expanded: wrapper.dataset.overflowExpanded || null
        };
      })()
    JS
    assert_operator cyberware_recollapsed["scrollHeight"], :>, cyberware_recollapsed["clientHeight"]
    assert_equal "false", cyberware_recollapsed["expanded"]

    find("#{scars_selector} [data-scroll-fade-target='toggleButton']").click
    assert_selector "#{scars_selector} [data-scroll-fade-target='toggleButton'][aria-expanded='true']", text: "Show less"
    scars_expanded = evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector('#{scars_selector} [data-scroll-fade-target="content"]');
        const wrapper = document.querySelector('#{scars_selector} [data-scroll-fade-target="toggleWrapper"]');
        const wrapperStyle = getComputedStyle(wrapper);
        return {
          maxHeight: getComputedStyle(el).maxHeight,
          scrollHeight: el.scrollHeight,
          clientHeight: el.clientHeight,
          expanded: wrapper.dataset.overflowExpanded || null,
          position: wrapperStyle.position,
          backgroundImage: wrapperStyle.backgroundImage
        };
      })()
    JS
    assert_equal "none", scars_expanded["maxHeight"]
    assert_operator scars_expanded["clientHeight"], :>=, scars_expanded["scrollHeight"]
    assert_operator scars_expanded["clientHeight"], :>, scars_initial["clientHeight"]
    assert_equal "true", scars_expanded["expanded"]
    assert_equal "static", scars_expanded["position"]
    assert_equal "none", scars_expanded["backgroundImage"]
  ensure
    current_window.resize_to(1400, 1400)
  end
end
