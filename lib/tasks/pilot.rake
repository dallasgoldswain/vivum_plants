# Pilot rollout (D315, docs/runbook.md).
namespace :pilot do
  desc "Turn on every implemented core capability for everyone (refuses those without a reviewed help topic)"
  task release_core: :environment do
    released, refused = Pilot.release_core!
    puts "Released: #{released.join(', ').presence || 'nothing new'}"
    refused.each { |key, reason| puts "Refused #{key}: #{reason}" }
  end

  desc "Turn on the pilot capabilities for one seller, by id or exact name (optionally only KEYS, space separated)"
  task :enable, [ :seller ] => :environment do |_, args|
    seller = Seller.find_by(id: args[:seller]) || Seller.find_by!(name: args[:seller])
    keys = Pilot.enable!(seller, keys: ENV["KEYS"].to_s.split)
    puts keys.any? ? "Enabled for #{seller.name}: #{keys.join(', ')}" : "No pilot capabilities are implemented yet; nothing to enable for #{seller.name}."
  end
end
