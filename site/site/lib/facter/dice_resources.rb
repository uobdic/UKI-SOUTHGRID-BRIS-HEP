# Draft custom fact for physical DICE workers.
require 'facter'
require 'json'
require 'open3'

module DiceResourceFact
  SYSTEM_MOUNTS = %w[/ /boot /boot/efi /usr /var /var/lib/containers/storage/overlay [SWAP]].freeze

  def self.command(*arguments)
    output, error, status = Open3.capture3({ 'LC_ALL' => 'C' }, *arguments)
    raise IOError, "#{arguments.first}: #{error.strip}" unless status.success?

    output
  end

  def self.probe(name)
    yield
  rescue SystemCallError, IOError, JSON::ParserError, ArgumentError, KeyError, TypeError => error
    Facter.warn("dice_resources: #{name}: #{error.message}")
    nil
  end

  def self.physical_cores
    topology = command('lscpu', '--all', '--parse=SOCKET,CORE')
    cores = topology.lines.map(&:strip).reject { |line| line.empty? || line.start_with?('#') }
    unless !cores.empty? && cores.all? { |line| line.match?(/\A\d+,\d+\z/) }
      raise IOError, 'CPU topology is incomplete'
    end

    cores.uniq.size
  end

  def self.system_backing?(device)
    mounts = Array(device['mountpoints'])
    (mounts & SYSTEM_MOUNTS).any? || Array(device['children']).any? do |child|
      system_backing?(child)
    end
  end

  def self.raw_disk_bytes(devices)
    counted = {}
    devices.select { |device| device['type'] == 'disk' }.each do |disk|
      partitions = Array(disk['children']).select { |child| child['type'] == 'part' }
      candidates = partitions.empty? ? [disk] : partitions
      candidates.reject { |device| system_backing?(device) }.each do |device|
        counted[device.fetch('maj:min')] = Integer(device.fetch('size'))
      end
    end
    counted.values.sum
  end

  def self.device_sizes(devices)
    devices.each_with_object({}) do |device, sizes|
      sizes[File.realpath(device.fetch('path'))] = Integer(device.fetch('size')) if device['type'] == 'lvm'
      sizes.merge!(device_sizes(Array(device['children'])))
    end
  end

  def self.ceph_raw_bytes(devices)
    sizes = device_sizes(devices)
    listing = JSON.parse(command(
      'lvs', '--readonly', '--reportformat', 'json',
      '-o', 'lv_path,lv_tags'
    ))
    data_volumes = listing.fetch('report').flat_map { |report| report.fetch('lv') }.filter_map do |volume|
      tags = volume.fetch('lv_tags').split(',')
      next unless tags.include?('ceph.type=block') || tags.include?('ceph.type=data')
      next unless tags.any? { |tag| tag.match?(/\Aceph\.osd_id=\d+\z/) }

      File.realpath(volume.fetch('lv_path'))
    end
    data_volumes.uniq.sum { |device| sizes.fetch(device) }
  end

  def self.legacy_block_devices
    listing = command('lsblk', '--bytes', '--pairs', '--paths', '--output',
                      'NAME,KNAME,PKNAME,TYPE,SIZE,MAJ:MIN,MOUNTPOINT')
    devices = listing.lines.reject { |line| line.strip.empty? }.map do |line|
      fields = line.scan(/([A-Z:]+)="([^"]*)"/).to_h
      {
        'path' => fields.fetch('NAME'),
        'kernel_name' => File.basename(fields.fetch('KNAME')),
        'parent' => File.basename(fields.fetch('PKNAME')),
        'type' => fields.fetch('TYPE'),
        'size' => Integer(fields.fetch('SIZE')),
        'maj:min' => fields.fetch('MAJ:MIN'),
        'mountpoints' => [fields.fetch('MOUNTPOINT')],
        'children' => []
      }
    end

    by_kernel_name = devices.group_by { |device| device.fetch('kernel_name') }
    devices.each do |device|
      by_kernel_name.fetch(device.fetch('parent'), []).each do |parent|
        parent.fetch('children').push(device)
      end
    end
    devices.select { |device| device.fetch('type') == 'disk' }
  end

  def self.collect(legacy_storage: false)
    cores = probe('physical cores') { physical_cores }
    memory = probe('memory') { Integer(File.read('/proc/meminfo')[/^MemTotal:\s+(\d+) kB$/, 1]) * 1024 }
    devices = probe('block topology') do
      next legacy_block_devices if legacy_storage

      JSON.parse(command('lsblk', '--bytes', '--json', '--tree',
                         '--output', 'NAME,PATH,TYPE,SIZE,MAJ:MIN,MOUNTPOINTS')).fetch('blockdevices')
    end

    # DICE's legacy workers do not host Ceph OSDs.
    ceph_bytes = legacy_storage ? 0 : devices && probe('Ceph capacity') { ceph_raw_bytes(devices) }

    {
      'physical_cores' => cores,
      'memory_bytes' => memory,
      'disk_raw_capacity_bytes' => devices && probe('disk capacity') { raw_disk_bytes(devices) },
      'ceph_raw_capacity_bytes' => ceph_bytes
    }
  end
end

Facter.add(:dice_resources) do
  confine kernel: 'Linux'
  confine { Facter.value(:networking)&.fetch('hostname', '')&.match?(/\Ahd\d+\z/) }
  setcode do
    os = Facter.value(:os) || {}
    legacy_storage = os['family'] == 'RedHat' && os.dig('release', 'major') == '7'
    DiceResourceFact.collect(legacy_storage: legacy_storage)
  end
end
