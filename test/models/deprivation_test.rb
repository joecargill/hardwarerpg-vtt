require "test_helper"

class DeprivationTest < ActiveSupport::TestCase
  setup do
    @bram = characters(:bram)
  end

  test "deprived defaults to false and toggles" do
    assert_not @bram.deprived?
    @bram.deprive!
    assert @bram.reload.deprived?
    assert @bram.recovery_blocked_by_deprivation?
    @bram.undeprive!
    assert_not @bram.reload.deprived?
  end

  test "short rest restores no stamina while deprived" do
    @bram.update!(stamina: 1)
    @bram.deprive!

    result = @bram.short_rest!

    assert result.deprived
    assert_not result.stamina_restored
    assert_equal 1, @bram.reload.stamina
  end

  test "sleep clears no fatigue and restores no stamina while deprived" do
    @bram.update!(stamina: 1)
    @bram.add_fatigue!
    @bram.deprive!

    result = @bram.nights_rest!

    assert_equal 0, result.fatigue_cleared
    assert_not result.stamina_restored
    assert_equal 1, @bram.reload.fatigue_count
    assert_equal 1, @bram.stamina
  end

  test "recovery blocks stamina, attributes and fatigue but still advances wounds and strain" do
    @bram.update!(stamina: 1, body: 10)
    @bram.add_fatigue!
    wound = @bram.add_condition!(:wound, value: 1, source: "cutting")
    strain = @bram.add_condition!(:strain, value: 1, source: "stress")
    @bram.deprive!

    result = @bram.recover!(days: 7, treatment: "home", restore_attributes: true)

    assert result.deprived
    assert_equal 0, result.fatigue_cleared
    assert_not result.stamina_restored
    assert_not result.attributes_restored
    assert_equal 1, @bram.reload.fatigue_count
    assert_equal 1, @bram.stamina
    assert_equal 10, @bram.body
    assert_not Item.exists?(wound.id)
    assert_not Item.exists?(strain.id)
  end

  test "recovery works normally when not deprived" do
    @bram.update!(stamina: 1)
    @bram.add_fatigue!

    result = @bram.recover!(days: 1)

    assert_not result.deprived
    assert result.stamina_restored
    assert_equal 1, result.fatigue_cleared
  end

  test "adjust_stat! blocks positive stamina delta while deprived" do
    @bram.update!(stamina: 1)
    @bram.deprive!

    @bram.adjust_stat!("stamina", 2)

    assert_equal 1, @bram.reload.stamina
  end

  test "adjust_stat! still decreases stamina while deprived" do
    @bram.update!(stamina: 3)
    @bram.deprive!

    @bram.adjust_stat!("stamina", -2)

    assert_equal 1, @bram.reload.stamina
  end

  test "adjust_stat! still adjusts attributes up and down while deprived" do
    @bram.update!(body: 10, agility: 10, control: 7)
    @bram.deprive!

    @bram.adjust_stat!("body", 2)
    @bram.adjust_stat!("agility", -1)
    @bram.adjust_stat!("control", 1)
    @bram.adjust_stat!("control", -2)

    @bram.reload
    assert_equal 12, @bram.body
    assert_equal 9, @bram.agility
    assert_equal 6, @bram.control
  end

  test "apply_stamina_max_improvement! raises stamina_max without raising stamina while deprived" do
    @bram.update!(stamina_max: 4, stamina: 4)
    @bram.deprive!

    old_max, new_max = @bram.apply_stamina_max_improvement!(6)

    assert_equal 4, old_max
    assert_equal 6, new_max
    assert_equal 6, @bram.reload.stamina_max
    assert_equal 4, @bram.stamina
  end

  test "update_profile raises stamina_max without raising stamina while deprived and still clamps down" do
    @bram.update!(stamina_max: 4, stamina: 4)
    @bram.deprive!

    assert @bram.update_profile(stamina_max: 6)
    assert_equal 6, @bram.reload.stamina_max
    assert_equal 4, @bram.stamina

    assert @bram.update_profile(stamina_max: 2)
    assert_equal 2, @bram.reload.stamina_max
    assert_equal 2, @bram.stamina
  end
end
