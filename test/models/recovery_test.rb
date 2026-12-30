require "test_helper"

class RecoveryTest < ActiveSupport::TestCase
  setup do
    @bram = characters(:bram)
    @bram.update!(gold: 5000)
  end

  test "home vs hospital vs therapy pacing and mixed-setting recovery" do
    wound = @bram.add_condition!(:wound, value: 3, source: "gunshot")
    strain = @bram.add_condition!(:strain, value: 2)

    assert_equal 21, wound.recovery_points_required
    assert_equal 21, wound.recovery_days_remaining("home")
    assert_equal 3, wound.recovery_days_remaining("hospital")
    assert_equal 21, wound.recovery_days_remaining("therapy")

    assert_equal 14, strain.recovery_points_required
    assert_equal 14, strain.recovery_days_remaining("home")
    assert_equal 2, strain.recovery_days_remaining("therapy")
    assert_equal 14, strain.recovery_days_remaining("hospital")

    # 2 days in Hospital advances Wound by 14 pts and Strain by 2 pts (home pace)
    result1 = @bram.recover!(days: 2, treatment: "hospital")
    assert_empty result1.recovered_wounds
    assert_empty result1.recovered_strains
    assert_equal 14, wound.reload.recovery_progress
    assert_equal 2, strain.reload.recovery_progress
    assert_equal 7, wound.recovery_points_remaining
    assert_equal 1, wound.recovery_days_remaining("hospital")
    assert_equal 7, wound.recovery_days_remaining("home")

    # 7 days at Home completes Wound (14 + 7 = 21) and advances Strain to 9/14
    result2 = @bram.recover!(days: 7, treatment: "home")
    assert_equal [ 3 ], result2.recovered_wounds
    assert_equal 3, result2.completed_wound_cycle_severity
    assert_empty result2.recovered_strains
    assert_not Item.exists?(wound.id)
    assert_nil @bram.reload.peak_recovered_wound_severity
    assert_equal 9, strain.reload.recovery_progress

    # 1 day in Therapy completes Strain (9 + 7 >= 14)
    result3 = @bram.recover!(days: 1, treatment: "therapy")
    assert_equal [ 2 ], result3.recovered_strains
    assert_equal 2, result3.completed_strain_cycle_severity
    assert_not Item.exists?(strain.id)
    assert_nil @bram.reload.peak_recovered_strain_severity
  end

  test "peak recovered severity persists across partial rests and resets on manual delete" do
    w2 = @bram.add_condition!(:wound, value: 2, source: "cutting")
    w8 = @bram.add_condition!(:wound, value: 8, source: "gunshot")

    # Recover w2 first (2 days in hospital), w8 stays at 14/56
    r1 = @bram.recover!(days: 2, treatment: "hospital")
    assert_equal [ 2 ], r1.recovered_wounds
    assert_nil r1.completed_wound_cycle_severity
    assert_equal 2, @bram.reload.peak_recovered_wound_severity

    # Recover w8 next (6 more days in hospital)
    r2 = @bram.recover!(days: 6, treatment: "hospital")
    assert_equal [ 8 ], r2.recovered_wounds
    assert_equal 8, r2.completed_wound_cycle_severity
    assert_nil @bram.reload.peak_recovered_wound_severity

    # Manual deletion bypasses peak tracking and clears stale peak when last wound deleted
    w4 = @bram.add_condition!(:wound, value: 4, source: "crushing")
    w6 = @bram.add_condition!(:wound, value: 6, source: "gunshot")
    @bram.recover!(days: 4, treatment: "hospital")
    assert_equal 4, @bram.reload.peak_recovered_wound_severity
    assert Item.exists?(w6.id)
    assert_not Item.exists?(w4.id)

    @bram.remove_condition!(w6.id)
    assert_nil @bram.reload.peak_recovered_wound_severity
  end

  test "short_rest!, nights_rest!, and recover! handle fatigue, stamina, attributes, and creds" do
    @bram.update!(stamina: 1, body: 10, agility: 8, gold: 500)
    9.times { @bram.add_fatigue! }
    @bram.add_condition!(:wound, value: 1, source: "gunshot")

    # Pack is 10/10 full -> short_rest! still restores underlying stamina even while effective_stamina is 0
    sr = @bram.short_rest!
    assert sr.stamina_restored
    assert_equal @bram.stamina_max, @bram.reload.stamina
    assert_equal 0, @bram.effective_stamina

    # nights_rest! clears ALL fatigue entries and restores underlying stamina
    @bram.update!(stamina: 2)
    @bram.pack.items.active.where(condition_kind: nil).destroy_all
    3.times { @bram.add_fatigue! }
    nr = @bram.nights_rest!
    assert_equal 3, nr.fatigue_cleared
    assert nr.stamina_restored
    assert_equal 0, @bram.reload.fatigue_count
    assert_equal @bram.stamina_max, @bram.stamina

    @bram.pack.items.active.destroy_all
    @bram.update!(stamina: 1)
    9.times { @bram.add_fatigue! }
    @bram.add_condition!(:wound, value: 1, source: "gunshot")

    # Extended 1-day hospital recovery clears fatigue, removes wound, deducts 200 creds, restores stamina, does NOT restore attributes (< 7 days)
    res = @bram.recover!(days: 1, treatment: "hospital")
    assert_equal 9, res.fatigue_cleared
    assert_equal [ 1 ], res.recovered_wounds
    assert res.stamina_restored
    assert_not res.attributes_restored
    assert_equal 200, res.creds_spent
    assert_equal 300, @bram.reload.gold
    assert_equal @bram.stamina_max, @bram.stamina
    assert_equal 10, @bram.body
    assert_equal 8, @bram.agility

    # Extended 7-day (1+ week) home recovery automatically restores damaged attributes
    res_week = @bram.recover!(days: 7, treatment: "home")
    assert res_week.attributes_restored
    assert_equal @bram.body_max, @bram.reload.body
    assert_equal @bram.agility_max, @bram.agility

    # Insufficient creds raises RecordInvalid without mutating state
    @bram.update!(gold: 300)
    @bram.add_condition!(:wound, value: 2, source: "gunshot")
    assert_raises(ActiveRecord::RecordInvalid) do
      @bram.recover!(days: 2, treatment: "hospital")
    end
    assert_equal 300, @bram.reload.gold
    assert_equal 1, @bram.active_wounds.size
  end

  test "condition severity cannot be changed mid-recovery" do
    wound = @bram.add_condition!(:wound, value: 4, source: "gunshot")
    @bram.recover!(days: 3, treatment: "hospital")
    assert_equal 21, wound.reload.recovery_progress

    assert_not wound.update(condition_value: 2)
    assert_includes wound.errors[:condition_value], "cannot be changed after creation"
    assert_equal 4, wound.reload.condition_value
    assert_equal 21, wound.recovery_progress
    assert_equal 28, wound.recovery_points_required
  end

  test "recovery_remaining_label uses full words and damaged_attribute_changes lists damaged attributes" do
    wound = @bram.add_condition!(:wound, value: 3, source: "gunshot")
    assert_equal "3 weeks", wound.recovery_remaining_label("home")
    assert_equal "3 days", wound.recovery_remaining_label("hospital")

    wound.advance_recovery!(days: 1, treatment: "hospital")
    wound.advance_recovery!(days: 5, treatment: "home")
    assert_equal "1 week 2 days", wound.recovery_remaining_label("home")
    assert_equal "2 days", wound.recovery_remaining_label("hospital")

    wound.advance_recovery!(days: 2, treatment: "home")
    assert_equal "1 week", wound.recovery_remaining_label("home")
    assert_equal "1 day", wound.recovery_remaining_label("hospital")

    @bram.update!(body: 10, control: 7)
    assert_equal [
      { stat: "body", label: "BOD", from: 10, to: 14 },
      { stat: "control", label: "CTL", from: 7, to: 9 }
    ], @bram.damaged_attribute_changes
  end
end
