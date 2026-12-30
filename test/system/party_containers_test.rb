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

    assert_selector "#{car_selector} [data-section-toggle-target='content']"
    assert_selector "#{vault_selector} [data-section-toggle-target='content']"

    within(car_selector) do
      find("button[aria-label='Toggle Car']").click
      assert_selector "button[aria-label='Toggle Car'][aria-expanded='false']"
      assert_selector "h3", text: "Car"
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
end
