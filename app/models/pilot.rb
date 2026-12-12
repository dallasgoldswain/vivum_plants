# Pilot rollout (D315). Core capabilities are released to everyone once their help topics are
# reviewed (the release guard refuses any that aren't); pilot capabilities go on one seller at
# a time. Each Flipper change is already audited; these add one summary event per run.
module Pilot
  # Implemented core capabilities, turned on for everyone. Returns [released, refused].
  def self.release_core!
    released, refused = [], {}
    Capabilities.registry.select { it.implemented? && it.state == "core" }.each do |definition|
      next if Flipper.enabled?(definition.key)

      Flipper.enable(definition.key)
      released << definition.key
    rescue FlagReleaseGuard::Refused => error
      refused[definition.key] = error.message
    end
    Audit.record("pilot.core_released", actor: nil, details: { released: released, refused: refused.keys })
    [ released, refused ]
  end

  # Implemented pilot capabilities for one seller (internal operator switches excluded), or the
  # given keys. Returns the keys turned on.
  def self.enable!(seller, keys: nil)
    keys = Array(keys).presence || Capabilities.registry.select { it.implemented? && it.state == "pilot" && !it.internal? }.map(&:key)
    unknown = keys - Capabilities.registry.keys
    raise ArgumentError, "Unknown capabilities: #{unknown.join(', ')}" if unknown.any?

    keys.each { Flipper.enable_actor(it, seller) }
    Audit.record("pilot.seller_enabled", actor: nil, target: seller, details: { capabilities: keys })
    keys
  end
end
