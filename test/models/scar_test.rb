require "test_helper"

class ScarTest < ActiveSupport::TestCase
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

  test "recovering wound and strain above superficial logs descriptive scar names and skips superficial or manual delete" do
    @bram.add_condition!(:wound, value: 1, source: "gunshot")
    @bram.add_condition!(:wound, value: 3, source: "gunshot")
    @bram.add_condition!(:wound, value: 6, source: "cutting")
    @bram.add_condition!(:strain, value: 6)

    @bram.recover!(days: 42, treatment: "home", rng: FixedRng.new(1, 1, 1, 1))

    assert_equal [
      "Gunshot: Clean through",
      "Cutting: Severed muscle",
      "Stress: Burnout"
    ], @bram.scars.reload.pluck(:description)

    manual_wound = @bram.add_condition!(:wound, value: 4, source: "crushing")
    @bram.remove_condition!(manual_wound.id)
    assert_equal 3, @bram.scars.reload.count
  end

  test "stat improvement roll records only the delta on the peak scar and leaves no-gain/at-cap blank" do
    @bram.update!(body_base: 10, body_max: 10, body: 10, control_base: 16, control_max: 16, control: 16)

    # Critical Wound (+2 BOD)
    @bram.add_condition!(:wound, value: 8, source: "crushing")
    @bram.recover!(days: 8, treatment: "hospital", rng: FixedRng.new(1, 5, 5, 5, 2))

    wound_scar = @bram.scars.order(:id).last
    assert_equal "Crushing: Mangled limb", wound_scar.description
    assert_equal "+2 BOD", wound_scar.stat_gain_label

    # Critical Strain capped at 18 -> +2 CTL (even though 1d6 rolled 5)
    @bram.add_condition!(:strain, value: 8)
    @bram.recover!(days: 8, treatment: "therapy", rng: FixedRng.new(6, 6, 6, 5))

    strain_scar = @bram.scars.order(:id).last
    assert_equal "Stress: Dissociation", strain_scar.description
    assert_equal "+2 CTL", strain_scar.stat_gain_label

    # No increase leaves stat_gain_label nil
    @bram.update!(stamina_max: 6, stamina: 6)
    @bram.add_condition!(:wound, value: 2, source: "gunshot")
    @bram.recover!(days: 2, treatment: "hospital", rng: FixedRng.new(3))
    assert_nil @bram.scars.order(:id).last.stat_gain_label

    # Negative delta formats cleanly
    scar = @bram.scars.create!(condition_kind: "strain", condition_source: "stress", description: "Stress: Synaptic shock")
    scar.record_stat_gain!(stat: "control", delta: -1)
    assert_equal "-1 CTL", scar.stat_gain_label
  end

  test "multi-wound cycles attach improvement delta to the highest-severity scar in either order" do
    @bram.update!(body_base: 10, body_max: 10, body: 10)

    # Descending: Wound 8 recovers first, then Wound 2 recovers -> gain attaches to Wound 8 scar
    w8 = @bram.add_condition!(:wound, value: 8, source: "cutting")
    w2 = @bram.add_condition!(:wound, value: 2, source: "gunshot")
    w8.update!(recovery_progress: 49)

    @bram.recover!(days: 1, treatment: "hospital")
    @bram.recover!(days: 1, treatment: "hospital", rng: FixedRng.new(1, 5, 5, 6, 3))

    severed = @bram.scars.find_by!(description: "Cutting: Severed limb")
    clean = @bram.scars.find_by!(description: "Gunshot: Clean through")
    assert_equal "+3 BOD", severed.stat_gain_label
    assert_nil clean.stat_gain_label
    assert_not Item.exists?(w2.id)
  end

  test "destroying a character with scars and peak scar pointers succeeds" do
    w8 = @bram.add_condition!(:wound, value: 8, source: "gunshot")
    @bram.add_condition!(:wound, value: 2, source: "cutting")
    w8.update!(recovery_progress: 49)
    @bram.recover!(days: 1, treatment: "hospital")

    assert_not_nil @bram.reload.peak_recovered_wound_scar
    assert_difference -> { Character.count }, -1 do
      @bram.destroy!
    end
  end

  test "scars are ordered chronologically by created_at then id" do
    t1 = 3.days.ago
    t2 = 2.days.ago
    t3 = 1.day.ago

    @bram.scars.create!(condition_kind: "wound", condition_source: "gunshot", description: "Gunshot: Third", created_at: t3)
    @bram.scars.create!(condition_kind: "wound", condition_source: "cutting", description: "Cutting: First", created_at: t1)
    @bram.scars.create!(condition_kind: "strain", condition_source: "stress", description: "Stress: Second", created_at: t2)

    assert_equal [
      "Cutting: First",
      "Stress: Second",
      "Gunshot: Third"
    ], @bram.scars.reload.pluck(:description)
  end

  test "multi-condition recovery logs scars in completion order regardless of pack slot order" do
    # Add a higher-severity wound first (slot 1, takes 42 days at home) and a lower-severity strain second (slot 2, takes 14 days at home).
    # Even if the wound sits in an earlier slot, the faster-healing strain completes first and must be logged first.
    @bram.add_condition!(:wound, value: 6, source: "cutting")
    @bram.add_condition!(:strain, value: 2)

    @bram.recover!(days: 42, treatment: "home", rng: FixedRng.new(1, 1, 1))

    assert_equal [
      "Stress: Hypersensitivity",
      "Cutting: Severed muscle"
    ], @bram.scars.reload.pluck(:description)
  end
end
