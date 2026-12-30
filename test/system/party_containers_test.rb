require "application_system_test_case"

class PartyContainersTest < ApplicationSystemTestCase
  setup do
    @user = users(:alice)
    @party = parties(:iron_lanterns)
    @car = containers(:car)
    @vault = containers(:vault)
  end

  test "minimizing one shared container hides only its slots and persists in sessionStorage" do
    sign_in_as(@user)
    visit party_path(@party)

    car_selector = "#container_#{@car.id}"
    vault_selector = "#container_#{@vault.id}"

    assert_selector "#{car_selector}.panel-module [data-section-toggle-target='content']"
    assert_selector "#{vault_selector}.panel-module [data-section-toggle-target='content']"

    within(car_selector) do
      assert_selector "a.panel-module-bar-action[aria-label='Edit Car']"
      find("button.panel-module-bar-toggle[aria-label='Toggle Car']").click
      assert_selector "button.panel-module-bar-toggle[aria-label='Toggle Car'][aria-expanded='false']"
      assert_selector "h3.panel-module-title", text: /Car/i
      assert_no_selector "[data-section-toggle-target='content']", visible: true
    end

    within(vault_selector) do
      assert_selector "button[aria-label='Toggle Vault'][aria-expanded='true']"
      assert_selector "[data-section-toggle-target='content']", visible: true
    end

    # Persists across page reload
    visit party_path(@party)

    within(car_selector) do
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='false']"
      assert_no_selector "[data-section-toggle-target='content']", visible: true
    end

    within(vault_selector) do
      assert_selector "button[aria-label='Toggle Vault'][aria-expanded='true']"
      assert_selector "[data-section-toggle-target='content']", visible: true
    end

    within(car_selector) do
      find("button[aria-label='Toggle Car']").click
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='true']"
      assert_selector "[data-section-toggle-target='content']", visible: true
    end
  end

  test "shared containers start minimized on mobile and expanding one persists in sessionStorage" do
    sign_in_as(@user)
    page.current_window.resize_to(390, 844)
    visit party_path(@party)

    car_selector = "#container_#{@car.id}"
    vault_selector = "#container_#{@vault.id}"

    within(car_selector) do
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='false']"
      assert_no_selector "[data-section-toggle-target='content']", visible: true
    end

    within(vault_selector) do
      assert_selector "button[aria-label='Toggle Vault'][aria-expanded='false']"
      assert_no_selector "[data-section-toggle-target='content']", visible: true
    end

    within(car_selector) do
      find("button[aria-label='Toggle Car']").click
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='true']"
      assert_selector "[data-section-toggle-target='content']", visible: true
    end

    within(vault_selector) do
      assert_selector "button[aria-label='Toggle Vault'][aria-expanded='false']"
      assert_no_selector "[data-section-toggle-target='content']", visible: true
    end

    visit party_path(@party)

    within(car_selector) do
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='true']"
      assert_selector "[data-section-toggle-target='content']", visible: true
    end

    within(vault_selector) do
      assert_selector "button[aria-label='Toggle Vault'][aria-expanded='false']"
      assert_no_selector "[data-section-toggle-target='content']", visible: true
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "minimizing Storage hides Bank, containers, and Storage Trash while keeping + Container and preserving inner collapse states" do
    sign_in_as(@user)
    visit party_path(@party)

    car_selector = "#container_#{@car.id}"
    vault_selector = "#container_#{@vault.id}"
    storage_selector = "[data-section-toggle-key-value='party-#{@party.id}-storage']"

    within(car_selector) do
      find("button[aria-label='Toggle Car']").click
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='false']"
    end

    within(storage_selector) do
      assert_selector "a[href='#{new_party_container_path(@party)}']", visible: true
      assert_selector "a[href='#{party_trash_path(@party)}']", visible: true

      find("button[aria-label='Toggle Storage']").click
      assert_selector "button[aria-label='Toggle Storage'][aria-expanded='false']"
      assert_selector "a[href='#{new_party_container_path(@party)}']", visible: true
      assert_no_selector "a[href='#{party_trash_path(@party)}']", visible: true
      assert_no_selector "#shared_creds_party_#{@party.id}", visible: true
      assert_no_selector car_selector, visible: true
      assert_no_selector vault_selector, visible: true

      find("button[aria-label='Toggle Storage']").click
      assert_selector "button[aria-label='Toggle Storage'][aria-expanded='true']"
      assert_selector "a[href='#{party_trash_path(@party)}']", visible: true
      assert_selector "#shared_creds_party_#{@party.id}", visible: true
    end

    within(car_selector) do
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='false']"
      assert_no_selector "[data-section-toggle-target='content']", visible: true
    end

    within(vault_selector) do
      assert_selector "button[aria-label='Toggle Vault'][aria-expanded='true']"
      assert_selector "[data-section-toggle-target='content']", visible: true
    end
  end

  test "minimizing Party Members on mobile hides view mode and Trash while keeping + Character visible" do
    sign_in_as(@user)
    page.current_window.resize_to(390, 844)
    visit party_path(@party)

    members_selector = "[data-section-toggle-key-value='party-#{@party.id}-members']"

    within(members_selector) do
      assert_selector "[role='group'][aria-label='Party Members view mode']", visible: true
      assert_selector "a[href='#{party_trash_path(@party)}']", visible: true
      assert_selector "summary", text: "+ Character", visible: true

      find("button[aria-label='Toggle Party Members']").click
      assert_selector "button[aria-label='Toggle Party Members'][aria-expanded='false']"
      assert_no_selector "[role='group'][aria-label='Party Members view mode']", visible: true
      assert_no_selector "a[href='#{party_trash_path(@party)}']", visible: true
      assert_selector "summary", text: "+ Character", visible: true

      find("button[aria-label='Toggle Party Members']").click
      assert_selector "[role='group'][aria-label='Party Members view mode']", visible: true
      assert_selector "a[href='#{party_trash_path(@party)}']", visible: true
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "party view popovers clamp inside mobile viewport, dismiss on Escape or outside click, and return focus" do
    sign_in_as(users(:gm))
    page.current_window.resize_to(390, 844)
    visit party_path(@party)

    assert_selector "button[aria-label='Open navigation menu']"
    assert_selector "details[data-controller='popover'][data-popover-initialized='true']", count: 2
    page.driver.browser.execute_async_script("const done = arguments[0]; document.fonts.ready.then(() => done(true));")

    [ "Invite Players", "+ Character" ].each do |label|
      summary = find("details[data-controller='popover'] > summary", text: label)
      summary.click
      assert_selector "details[data-controller='popover'][open] > summary[aria-expanded='true']", text: label

      panel = summary.find(:xpath, "..").find("[data-popover-target='panel']")
      metrics = evaluate_script(<<~JS, panel)
        ((el) => {
          const rect = el.getBoundingClientRect();
          return {
            left: rect.left,
            right: rect.right,
            vw: document.documentElement.clientWidth
          };
        })(arguments[0])
      JS
      assert_operator metrics["left"], :>=, 0
      assert_operator metrics["right"], :<=, metrics["vw"]

      summary.send_keys(:escape)
      assert_selector "details[data-controller='popover']:not([open]) > summary[aria-expanded='false']", text: label
      assert_no_selector "details[open]"
      assert_equal summary.native, page.driver.browser.switch_to.active_element

      summary.click
      assert_selector "details[data-controller='popover'][open] > summary[aria-expanded='true']", text: label
      find("h1", text: @party.name).click
      assert_selector "details[data-controller='popover']:not([open]) > summary[aria-expanded='false']", text: label
      assert_no_selector "details[open]"
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "party members list view persists across Turbo morph refreshes" do
    sign_in_as(@user)
    visit party_path(@party)
    assert_selector "[data-section-toggle-initialized='true']"
    assert_selector "dialog#item_editor_dialog[data-item-dialog-initialized='true']", visible: :all

    find("button[aria-label='List view']").click
    assert_selector "button[aria-label='List view'][aria-pressed='true']"
    assert_selector "[data-view-mode-target='list']", visible: true
    assert_no_selector "[data-view-mode-target='gallery']", visible: true

    within("#shared_creds_party_#{@party.id}") do
      find("a[href='#{edit_party_gold_path(@party)}']").click
    end
    assert_selector "dialog#item_editor_dialog[open]"
    within("dialog#item_editor_dialog") do
      click_button "Save"
    end
    assert_no_selector "dialog#item_editor_dialog[open]"

    assert_selector "button[aria-label='List view'][aria-pressed='true']"
    assert_selector "[data-view-mode-target='list']", visible: true
    assert_no_selector "[data-view-mode-target='gallery']", visible: true
  end

  test "assign character modal maintains readable contrast on selected player row" do
    sign_in_as(users(:gm))
    visit party_path(@party)
    assert_selector "[data-section-toggle-initialized='true']"
    assert_selector "dialog#item_editor_dialog[data-item-dialog-initialized='true']", visible: :all
    page.driver.browser.execute_async_script("const done = arguments[0]; document.fonts.ready.then(() => done(true));")

    execute_script(<<~JS)
      window.__diag = [];
      document.addEventListener("click", (e) => {
        window.__diag.push({ type: "click:capture", tag: e.target?.tagName, text: e.target?.textContent?.trim()?.slice(0, 30), dp: e.defaultPrevented });
      }, true);
      ["turbo:click", "turbo:before-fetch-request", "turbo:before-fetch-response", "turbo:frame-load", "turbo:frame-missing", "turbo:fetch-request-error"].forEach((ev) => {
        document.addEventListener(ev, (e) => {
          window.__diag.push({ type: ev, url: e.detail?.url || e.detail?.fetchResponse?.response?.url, status: e.detail?.fetchResponse?.statusCode, target: e.target?.id || e.target?.tagName });
        });
      });
      document.getElementById("item_editor_dialog")?.addEventListener("close", () => {
        window.__diag.push({ type: "dialog:close" });
      });
    JS

    click_link "Manage Party"
    begin
      assert_selector "dialog#item_editor_dialog[open]", wait: 5
    rescue Minitest::Assertion => e
      diag = evaluate_script(<<~JS)
        (() => {
          const dialog = document.getElementById("item_editor_dialog");
          const frame = document.getElementById("item_editor_frame");
          const link = document.querySelector("a[href*='/management']");
          const r = link?.getBoundingClientRect();
          const hit = r ? document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2) : null;
          return {
            url: window.location.href,
            dialogOpen: dialog?.open,
            initialized: dialog?.dataset?.itemDialogInitialized,
            frameSrc: frame?.getAttribute("src"),
            frameHtml: frame?.innerHTML?.slice(0, 120),
            turboLoaded: Boolean(window.Turbo),
            viewport: { w: window.innerWidth, h: window.innerHeight },
            linkRect: r ? { left: r.left, top: r.top, width: r.width, height: r.height } : null,
            hitTag: hit?.outerHTML?.slice(0, 120),
            events: window.__diag
          };
        })()
      JS
      raise Minitest::Assertion, "#{e.message}\nDiagnostics: #{diag.inspect}"
    end

    within("dialog#item_editor_dialog") do
      find("a[aria-label='Assign #{characters(:pip).name}']").click
      assert_selector "h2", text: "Assign #{characters(:pip).name}"

      alice_label = find("label", text: users(:alice).display_name)
      alice_label.click
      choice_row = alice_label.find(".choice-row")
      colors = evaluate_script(<<~JS, choice_row)
        ((el) => {
          const style = getComputedStyle(el);
          return { color: style.color, backgroundColor: style.backgroundColor };
        })(arguments[0])
      JS
      assert_not_equal colors["color"], colors["backgroundColor"]
    end
  end
end
