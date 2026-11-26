require "test_helper"

class ResetDemoSandboxJobTest < ActiveJob::TestCase
  test "perform resets demo sandbox when enabled" do
    original = ENV["DEMO_MODE"]
    ENV["DEMO_MODE"] = "true"

    _, party = DemoSandbox.reset!
    party.update!(gold: 123)

    ResetDemoSandboxJob.perform_now

    new_party = DemoSandbox.party
    assert_not_equal party.id, new_party.id
    assert_equal 2400, new_party.gold
  ensure
    if original.nil?
      ENV.delete("DEMO_MODE")
    else
      ENV["DEMO_MODE"] = original
    end
  end

  test "perform skips reset when DEMO_MODE is false" do
    original = ENV["DEMO_MODE"]
    _, party = DemoSandbox.reset!
    party.update!(gold: 123)

    ENV["DEMO_MODE"] = "false"
    ResetDemoSandboxJob.perform_now

    assert_equal 123, party.reload.gold
  ensure
    if original.nil?
      ENV.delete("DEMO_MODE")
    else
      ENV["DEMO_MODE"] = original
    end
  end
end
