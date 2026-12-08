# Draft connectivity fact for Linux DICE hosts.
require 'facter'
require 'open3'

module DiceConnectivityFact
  ROUTE_TARGETS = { 'dice_private_ipv4' => %w[10.129.5.57 10.129.5.1].freeze }.freeze

  def self.read_attribute(path)
    File.read(path).strip
  rescue SystemCallError, IOError
    nil
  end

  def self.route_interface(target)
    output, error, status = Open3.capture3({ 'LC_ALL' => 'C' }, 'ip', '-4', 'route', 'get', target)
    unless status.success?
      Facter.warn("dice_connectivity: route to #{target}: #{error.strip}")
      return nil
    end

    output[/\bdev\s+(\S+)/, 1]
  rescue SystemCallError => error
    Facter.warn("dice_connectivity: #{error.message}")
    nil
  end

  def self.link(interface, sysfs)
    prefix = File.join(sysfs, interface)
    speed = read_attribute(File.join(prefix, 'speed'))
    carrier = read_attribute(File.join(prefix, 'carrier'))
    {
      'interface' => interface,
      'carrier' => { '1' => true, '0' => false }[carrier],
      'speed_mbps' => speed && speed.to_i.positive? && carrier != '0' ? speed.to_i : nil
    }
  end

  def self.lacp_members(interface, bonding_proc)
    status = read_attribute(File.join(bonding_proc, interface))
    return nil unless status

    header, *members = status.split(/^Slave Interface:\s*/)
    aggregator = header[/^\s*Aggregator ID:\s*(\d+)/, 1]
    return nil unless aggregator && aggregator.to_i.positive?

    members.each_with_object([]) do |member, active|
      next unless member[/^Aggregator ID:\s*(\d+)/, 1] == aggregator
      next unless member.match?(/^MII Status:\s*up\s*$/)

      active << member.lines.first.strip
    end
  end

  def self.bond_details(interface, sysfs, bonding_proc)
    prefix = File.join(sysfs, interface, 'bonding')
    mode = read_attribute(File.join(prefix, 'mode')).to_s.split.first
    member_names = read_attribute(File.join(prefix, 'slaves'))&.split
    members = member_names&.map { |name| link(name, sysfs) }

    details = { 'interface' => interface, 'mode' => mode, 'members' => members }
    if mode == 'active-backup'
      active = read_attribute(File.join(prefix, 'active_slave'))
      details['active_member'] = active unless active.to_s.empty?
      details['speed_mbps'] = members&.find { |member| member['interface'] == active }&.fetch('speed_mbps')
    elsif mode == '802.3ad'
      active = lacp_members(interface, bonding_proc)
      details['aggregator_members'] = active
      speeds = active&.map do |name|
        members&.find { |member| member['interface'] == name }&.fetch('speed_mbps')
      end
      details['aggregate_speed_mbps'] = speeds.sum if speeds && !speeds.empty? && speeds.all?
    end
    details
  end

  def self.uplinks(interface, sysfs, bonding_proc, visited = [])
    return [] if visited.include?(interface)

    prefix = File.join(sysfs, interface)
    if File.directory?(File.join(prefix, 'bonding'))
      return [bond_details(interface, sysfs, bonding_proc)]
    end

    lower = Dir.glob(File.join(prefix, 'lower_*')).map do |path|
      File.basename(path).sub(/^lower_/, '')
    end
    if lower.empty?
      return File.exist?(File.join(prefix, 'device')) ? [link(interface, sysfs)] : []
    end

    lower.flat_map do |name|
      uplinks(name, sysfs, bonding_proc, visited + [interface])
    end.uniq
  end

  def self.collect
    ROUTE_TARGETS.each_with_object({}) do |(network, targets), routes|
      target = nil
      interface = nil
      targets.each do |candidate|
        device = route_interface(candidate)
        next if device.nil? || device == 'lo'

        target = candidate
        interface = device
        break
      end
      routes[network] = {
        'target' => target,
        'interface' => interface,
        'uplinks' => interface && uplinks(interface, '/sys/class/net', '/proc/net/bonding')
      }
    end
  end
end

Facter.add(:dice_connectivity) do
  confine kernel: 'Linux'
  setcode { DiceConnectivityFact.collect }
end
