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

  test "minimizing Storage hides Party Creds, containers, and Storage Trash while keeping + Container and preserving inner collapse states" do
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
end
