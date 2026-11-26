class ResetDemoSandboxJob < ApplicationJob
  queue_as :default

  def perform
    return unless DemoSandbox.enabled?

    DemoSandbox.reset!
  end
end
