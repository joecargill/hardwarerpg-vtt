require "test_helper"

class DemoSandboxTest < ActiveSupport::TestCase
  test "reset! seeds demo users, party, characters, containers, items, and trash" do
    player, party = DemoSandbox.reset!

    assert player.demo?
    assert_equal DemoSandbox::PLAYER_EMAIL, player.email_address
    assert_equal "Demo Player", player.name
    assert_equal "light", player.theme

    gm = User.find_by!(email_address: DemoSandbox::GM_EMAIL)
    teammate = User.find_by!(email_address: DemoSandbox::TEAMMATE_EMAIL)
    assert gm.demo?
    assert teammate.demo?

    assert party.demo?
    assert_equal DemoSandbox::PARTY_NAME, party.name
    assert_equal 2400, party.gold
    assert party.game_master?(gm)
    assert party.player?(player)
    assert party.player?(teammate)

    assert_equal 3, party.characters.count
    tomasz = party.characters.find_by!(name: "Tomasz Kowalski")
    naomi = party.characters.find_by!(name: "Naomi Sato")
    elena = party.characters.find_by!(name: "Elena Vance")
    assert_equal player, tomasz.user
    assert_equal teammate, naomi.user
    assert elena.unassigned?

    assert_equal 4, party.containers.count
    assert_equal 1, party.trashed_items.count
    assert_equal 3, tomasz.armor
    assert_equal 1, naomi.armor
    assert_equal 2, naomi.buffer
    assert_equal 1, elena.armor
    assert_equal 1, elena.pack.items.active.conditions.count
    assert tomasz.petty_items.any? { |item| item.name == "Magnesium Strips" && item.uses == 2 }
  end

  test "reset! populates background, age, traits, custom traits, and bonds for all demo characters" do
    _, party = DemoSandbox.reset!

    {
      "Tomasz Kowalski" => [ 34, "nomad" ],
      "Naomi Sato" => [ 25, "street_kid" ],
      "Elena Vance" => [ 29, "corpo" ]
    }.each do |name, (expected_age, expected_background)|
      character = party.characters.find_by!(name: name)
      assert_equal expected_background, character.background
      assert_includes 12..50, character.age
      assert_equal expected_age, character.age

      Character::Traits::TRAITS.each do |trait|
        value = character.public_send(trait)
        assert_predicate value, :present?
        assert_includes Character::Traits::TRAIT_TABLES.fetch(trait), value
      end

      assert_equal 2, character.character_traits.count
      assert character.character_traits.all? { |t| t.label == CharacterTrait::DEFAULT_LABEL }
      assert_equal 2, character.custom_trait_list_items.size
      assert character.custom_trait_list_items.all? { |item| item.end_with?(".") }

      assert_equal 3, character.character_bonds.count
      assert_equal 3, character.bond_list_items.size
      assert character.character_bonds.all? { |b| b.name.present? && b.description.to_s.end_with?(".") }
      expected_ctl = character.max_stat("control")
      assert character.character_bonds.all? { |b| b.value == expected_ctl && b.value_max == expected_ctl }
    end
  end

  test "reset! restores mutated demo state without touching real users, parties, or sessions" do
    real_user = users(:alice)
    real_party = parties(:iron_lanterns)
    real_session = real_user.sessions.create!(user_agent: "Test", ip_address: "127.0.0.1")

    player, party = DemoSandbox.reset!
    demo_session = player.sessions.create!(user_agent: "Demo", ip_address: "127.0.0.1")

    party.update!(gold: 99_999)
    party.characters.create!(Character.roll_profile.merge(name: "Temporary Hero", user: player))
    tomasz = party.characters.find_by!(name: "Tomasz Kowalski")
    tomasz.add_condition!(:wound, value: 4, source: "gunshot")
    tomasz.character_traits.destroy_all
    tomasz.character_bonds.destroy_all
    party.containers.find_by!(name: "Car").destroy_and_trash_items!
    player.update!(name: "Vandalized", theme: "dark")

    new_player, new_party = DemoSandbox.reset!

    assert_not_equal party.id, new_party.id
    assert_equal 2400, new_party.gold
    assert_equal 3, new_party.characters.count
    restored_tomasz = new_party.characters.find_by!(name: "Tomasz Kowalski")
    assert_equal 2, restored_tomasz.character_traits.count
    assert_equal 3, restored_tomasz.character_bonds.count
    assert_equal 4, new_party.containers.count
    assert_equal 1, new_party.trashed_items.count
    assert_equal "Demo Player", new_player.name
    assert_equal "light", new_player.theme
    assert_nil Session.find_by(id: demo_session.id)

    assert User.exists?(real_user.id)
    assert Party.exists?(real_party.id)
    assert Session.exists?(real_session.id)
  end

  test "ensure_ready! lazily seeds when missing and reuses existing demo party" do
    player, party = DemoSandbox.ensure_ready!
    assert_equal DemoSandbox::PLAYER_EMAIL, player.email_address

    same_player, same_party = DemoSandbox.ensure_ready!
    assert_equal player.id, same_player.id
    assert_equal party.id, same_party.id
  end

  test "enabled? honors DEMO_MODE env var" do
    original = ENV["DEMO_MODE"]

    ENV["DEMO_MODE"] = "true"
    assert DemoSandbox.enabled?

    ENV["DEMO_MODE"] = "false"
    assert_not DemoSandbox.enabled?
  ensure
    if original.nil?
      ENV.delete("DEMO_MODE")
    else
      ENV["DEMO_MODE"] = original
    end
  end
end
