require "test_helper"

class RecoveryRollTest < ActiveSupport::TestCase
  class FixedRng
    def initialize(*values)
      @values = values
    end

    def rand(_range = nil)
      @values.shift || raise("FixedRng exhausted")
    end
  end

  setup do
    @bram = characters(:bram)
    @bram.update!(gold: 10_000)
  end

  test "every wound tier applies exact ruleset improvement mechanics" do
    # Superficial (1): no roll applied
    @bram.add_condition!(:wound, value: 1, source: "gunshot")
    res1 = @bram.recover!(days: 1, treatment: "hospital")
    assert_empty res1.improvement_results
    assert_equal [ "wound" ], res1.superficial_only_completions

    # Minor (2-3): 1d6 vs Max Stamina
    @bram.update!(stamina_max: 4, stamina: 4)
    @bram.add_condition!(:wound, value: 3, source: "cutting")
    res_minor = @bram.recover!(days: 3, treatment: "hospital", rng: FixedRng.new(6))
    result_minor = res_minor.improvement_results.sole
    assert_equal :increased, result_minor.outcome
    assert_equal [ 6 ], result_minor.check_dice
    assert_equal 6, @bram.reload.stamina_max
    assert_equal 6, @bram.stamina

    # Serious (4-5): 1d6 (1-3 BOD, 4-6 AGL) + 3d6 vs Base -> +1
    @bram.update!(body: 10, body_base: 10, body_max: 10)
    @bram.add_condition!(:wound, value: 5, source: "crushing")
    result_serious = @bram.recover!(days: 5, treatment: "hospital", rng: FixedRng.new(2, 5, 5, 5)).improvement_results.sole
    assert_equal :increased, result_serious.outcome
    assert_equal 2, result_serious.attribute_selection_roll
    assert_equal "body", result_serious.target_stat
    assert_equal 15, result_serious.check_total
    assert_equal 11, @bram.reload.body_base
    assert_equal 11, @bram.body_max
    assert_equal 11, @bram.body

    # Major (6-7): 2d6 vs Max Stamina (no increase when <= stamina_max)
    @bram.update!(stamina_max: 8, stamina: 8)
    @bram.add_condition!(:wound, value: 7, source: "gunshot")
    result_major = @bram.recover!(days: 7, treatment: "hospital", rng: FixedRng.new(3, 4)).improvement_results.sole
    assert_equal :no_increase, result_major.outcome
    assert_equal 7, result_major.check_total
    assert_equal 8, @bram.reload.stamina_max

    # Critical (8-9): 1d6 (BOD/AGL) + 3d6 vs Base -> +1d6 (max 18)
    @bram.update!(agility: 11, agility_base: 11, agility_max: 11)
    @bram.add_condition!(:wound, value: 9, source: "cutting")
    result_critical = @bram.recover!(days: 9, treatment: "hospital", rng: FixedRng.new(5, 6, 5, 5, 4)).improvement_results.sole
    assert_equal :increased, result_critical.outcome
    assert_equal "agility", result_critical.target_stat
    assert_equal 4, result_critical.increase_total
    assert_equal 15, @bram.reload.agility_base
    assert_equal 15, @bram.agility_max

    # Lethal (10-12): 3d6 vs Max Stamina, respecting effective_stamina = 0 when Pack full
    @bram.update!(stamina_max: 6, stamina: 6)
    @bram.add_condition!(:wound, value: 10, source: "gunshot")
    result_lethal = @bram.recover!(days: 10, treatment: "hospital", rng: FixedRng.new(5, 5, 4)).improvement_results.sole
    assert_equal :increased, result_lethal.outcome
    assert_equal 14, @bram.reload.stamina_max
    assert_equal 14, @bram.stamina
    (@bram.pack.capacity - @bram.pack.occupied_slot_count).times { @bram.add_fatigue! }
    assert_equal 0, @bram.effective_stamina
  end

  test "every strain tier applies exact ruleset improvement mechanics and preserves cyberware CTL clamping" do
    # Superficial (1)
    @bram.add_condition!(:strain, value: 1)
    res1 = @bram.recover!(days: 1, treatment: "therapy")
    assert_empty res1.improvement_results
    assert_equal [ "strain" ], res1.superficial_only_completions

    # Minor (2-3)
    @bram.update!(stamina_max: 3, stamina: 3)
    @bram.add_condition!(:strain, value: 2)
    @bram.recover!(days: 2, treatment: "therapy", rng: FixedRng.new(5))
    assert_equal 5, @bram.reload.stamina_max

    # Serious (4-5) with 2 installed cyberware (-2 Max CTL)
    @bram.installed_cyberware.add_catalog_item!("smartlink")
    @bram.installed_cyberware.add_catalog_item!("cybereyes")
    @bram.update!(control_base: 9, control_max: 9, control: 7)
    assert_equal 7, @bram.max_stat("control")

    @bram.add_condition!(:strain, value: 4)
    @bram.recover!(days: 4, treatment: "therapy", rng: FixedRng.new(5, 5, 4))
    assert_equal 10, @bram.reload.control_base
    assert_equal 10, @bram.control_max
    assert_equal 8, @bram.max_stat("control")
    assert_equal 8, @bram.control

    # Major (6-7)
    @bram.add_condition!(:strain, value: 6)
    @bram.recover!(days: 6, treatment: "therapy", rng: FixedRng.new(5, 5))
    assert_equal 10, @bram.reload.stamina_max

    # Critical (8-9) capped at 18
    @bram.update!(control_base: 16, control_max: 16, control: 14)
    @bram.add_condition!(:strain, value: 8)
    @bram.recover!(days: 8, treatment: "therapy", rng: FixedRng.new(6, 6, 6, 5))
    assert_equal 18, @bram.reload.control_base
    assert_equal 18, @bram.control_max
    assert_equal 16, @bram.max_stat("control")
    assert_equal 16, @bram.control

    # Already at 18 handles gracefully with :at_cap
    @bram.add_condition!(:strain, value: 8)
    at_cap_result = @bram.recover!(days: 8, treatment: "therapy", rng: FixedRng.new(6, 6, 6)).improvement_results.sole
    assert_equal :at_cap, at_cap_result.outcome
    assert_equal 18, @bram.reload.control_base

    # Lethal (10-12)
    @bram.add_condition!(:strain, value: 11)
    @bram.recover!(days: 11, treatment: "therapy", rng: FixedRng.new(5, 5, 5))
    assert_equal 15, @bram.reload.stamina_max
  end

  test "highest severity selection across multiple conditions in ascending and descending order" do
    # Ascending: Wound 2 recovers first, then Wound 8 -> Critical (8)
    @bram.add_condition!(:wound, value: 2, source: "gunshot")
    @bram.add_condition!(:wound, value: 8, source: "cutting")
    r1 = @bram.recover!(days: 2, treatment: "hospital")
    assert_empty r1.improvement_results
    r2 = @bram.recover!(days: 6, treatment: "hospital", rng: FixedRng.new(1, 3, 3, 3))
    assert_equal 8, r2.improvement_results.sole.severity

    # Descending: Wound 8 recovers first, then Wound 2 -> still Critical (8)!
    w8 = @bram.add_condition!(:wound, value: 8, source: "gunshot")
    w2 = @bram.add_condition!(:wound, value: 2, source: "cutting")
    w8.update!(recovery_progress: 49) # 7 pts remaining = 1 day in hospital
    r3 = @bram.recover!(days: 1, treatment: "hospital")
    assert_empty r3.improvement_results
    assert Item.exists?(w2.id)
    r4 = @bram.recover!(days: 1, treatment: "hospital", rng: FixedRng.new(1, 3, 3, 3))
    assert_equal 8, r4.improvement_results.sole.severity
  end

  test "simultaneous wound and strain completion applies two independent rolls and manual delete creates none" do
    @bram.add_condition!(:wound, value: 3, source: "gunshot")
    @bram.add_condition!(:strain, value: 5)

    res = @bram.recover!(days: 35, treatment: "home", rng: FixedRng.new(2, 3, 3, 3))
    assert_equal %w[ wound strain ], res.improvement_results.map(&:condition_kind)
    assert_equal [ 3, 5 ], res.improvement_results.map(&:severity)

    manual_wound = @bram.add_condition!(:wound, value: 6, source: "gunshot")
    @bram.remove_condition!(manual_wound.id)
    assert_nil @bram.reload.peak_recovered_wound_severity
  end

  test "Character::RecoveryImprovement validates condition kind and severity" do
    assert_raises(ArgumentError) do
      Character::RecoveryImprovement.apply!(character: @bram, condition_kind: "fatigue", severity: 4)
    end
    assert_raises(ArgumentError) do
      Character::RecoveryImprovement.apply!(character: @bram, condition_kind: "wound", severity: 1)
    end
  end
end
