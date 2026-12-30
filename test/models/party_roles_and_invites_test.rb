require "test_helper"

class PartyRolesAndInvitesTest < ActiveSupport::TestCase
  setup do
    @gm = users(:gm)
    @alice = users(:alice)
    @bob = users(:bob)
    @outsider = users(:outsider)
    @iron_lanterns = parties(:iron_lanterns)
    @rust_syndicate = parties(:rust_syndicate)
    @bram = characters(:bram)
    @lyra = characters(:lyra)
    @pip = characters(:pip)
    @vex = characters(:vex)
  end

  test "creating a party with create_with_game_master assigns creator as game master" do
    party = Party.create_with_game_master(user: @outsider, name: "The Copper Guild")

    assert party.persisted?
    assert party.game_master?(@outsider)
    assert_not party.player?(@outsider)
    assert_equal "game_master", party.role_for(@outsider)
  end

  test "same user can be game master in one party and player in another" do
    assert @gm.party_memberships.find_by!(party: @iron_lanterns).game_master?
    assert @gm.party_memberships.find_by!(party: @rust_syndicate).player?

    assert @alice.party_memberships.find_by!(party: @iron_lanterns).player?
    assert @alice.party_memberships.find_by!(party: @rust_syndicate).game_master?
  end

  test "build_character_for assigns player and leaves game master characters unassigned" do
    player_char = @iron_lanterns.build_character_for(user: @bob, **Character.roll_profile.merge(name: "Kael"))
    player_char.save!
    assert_equal @bob, player_char.user

    gm_char = @iron_lanterns.build_character_for(user: @gm, **Character.roll_profile.merge(name: "Barkiss"))
    gm_char.save!
    assert_nil gm_char.user
    assert gm_char.unassigned?

    assert_raises(ArgumentError) do
      @iron_lanterns.build_character_for(user: @outsider, **Character.roll_profile.merge(name: "Intruder"))
    end
  end

  test "character user validation rejects game masters and non-members" do
    invalid_gm_char = @iron_lanterns.characters.new(name: "Bad GM Char", user: @gm)
    assert_not invalid_gm_char.valid?
    assert_includes invalid_gm_char.errors[:user], "must be a player in this party"

    invalid_outsider_char = @iron_lanterns.characters.new(name: "Bad Outsider", user: @outsider)
    assert_not invalid_outsider_char.valid?
    assert_includes invalid_outsider_char.errors[:user], "must be a player in this party"
  end

  test "assign_to! assigns unassigned character to a party player and unassign! releases it" do
    assert @pip.unassigned?

    assert_raises(ActiveRecord::RecordInvalid) { @pip.assign_to!(@gm) }
    assert_raises(ActiveRecord::RecordInvalid) { @pip.assign_to!(@outsider) }

    @pip.assign_to!(@bob)
    assert_equal @bob, @pip.reload.user

    assert_raises(ActiveRecord::RecordInvalid) { @pip.assign_to!(@alice) }

    @pip.unassign!
    assert @pip.reload.unassigned?
  end

  test "generate_invite! creates active invite, revokes previous invite, and rejects non-GM" do
    old_invite = party_invites(:iron_lanterns_active)
    assert old_invite.active?

    assert_raises(ArgumentError) do
      @iron_lanterns.generate_invite!(created_by: @alice)
    end

    new_invite = @iron_lanterns.generate_invite!(created_by: @gm)
    assert new_invite.active?
    assert old_invite.reload.revoked?
    assert_equal new_invite, @iron_lanterns.active_invite
  end

  test "accept! adds non-member as player, preserves existing GM role, and rejects revoked invites" do
    active_invite = party_invites(:iron_lanterns_active)
    revoked_invite = party_invites(:iron_lanterns_revoked)

    assert_raises(ActiveRecord::RecordInvalid) do
      revoked_invite.accept!(@outsider)
    end

    # Existing GM accepting invite remains GM
    gm_membership = active_invite.accept!(@gm)
    assert gm_membership.game_master?

    # New user joins as player
    outsider_membership = active_invite.accept!(@outsider)
    assert outsider_membership.player?
    assert @iron_lanterns.player?(@outsider)
  end

  test "User#player_characters returns only assigned characters in parties where user is a player" do
    assert_equal [ @bram ], @alice.player_characters.to_a
    assert_equal [ @vex ], @gm.player_characters.to_a
    assert_equal [ @lyra ], @bob.player_characters.to_a

    # If bob is assigned pip in iron_lanterns, pip also appears in bob.player_characters
    @pip.assign_to!(@bob)
    assert_equal [ @lyra, @pip ].sort_by(&:id), @bob.player_characters.order(:id).to_a
  end
end
