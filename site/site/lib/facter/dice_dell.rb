# Draft read-only hardware inventory fact for Linux Dell PowerEdge hosts.
require 'facter'
require 'open3'

module DiceDellFact
  RACADM_PATHS = %w[
    /opt/dell/srvadmin/sbin/racadm
    /usr/sbin/racadm
    /usr/bin/racadm
  ].freeze

  def self.poweredge?(dmi_path = '/sys/class/dmi/id')
    vendor = File.read(File.join(dmi_path, 'sys_vendor')).strip
    model = File.read(File.join(dmi_path, 'product_name')).strip
    vendor.match?(/\ADell\b/i) && model.match?(/\APowerEdge\b/i)
  rescue SystemCallError, IOError
    false
  end

  def self.query(racadm, *arguments)
    output, status = Open3.capture2(
      { 'LC_ALL' => 'C' }, '/usr/bin/timeout', '-k', '1s', '5s',
      racadm, *arguments, err: File::NULL
    )
    return unless status.success?

    # RACADM uses carriage returns and may print the progress banner twice.
    result = output.tr("\r", "\n").gsub('Please wait while the raid config data is being fetched.', '')
    result unless result.match?(/^\s*ERROR\b/i)
  rescue SystemCallError, IOError
    nil
  end

  def self.versions(output)
    return {} unless output

    fields = {
      'idrac_version' => /^[ \t]*(?:iDRAC|Integrated Dell Remote Access Controller) Version[ \t]*=[ \t]*([\d.]+)[ \t]*$/i,
      'lifecycle_controller_version' => /^[ \t]*Lifecycle Controller Version[ \t]*=[ \t]*([\d.]+)[ \t]*$/i
    }
    fields.each_with_object({}) do |(name, pattern), inventory|
      version = output[pattern, 1]
      inventory[name] = version if version
    end
  end

  def self.controllers(output)
    return [] unless output

    controllers = []
    current = nil
    output.each_line do |line|
      field = line.strip
      case field
      when /\A((?:RAID|AHCI|HBA)\.[[:alnum:]._-]+)\z/i
        current = { 'id' => Regexp.last_match(1) }
        controllers << current
      when /\AName\s*=\s*(\S.*)\z/i
        current['model'] = Regexp.last_match(1) if current
      when /\AFirmwareVersion\s*=\s*(\S.*)\z/i
        current['firmware_version'] = Regexp.last_match(1) if current
      end
    end
    controllers.select { |controller| controller['model'] || controller['firmware_version'] }
  end

  def self.disk_count(output, pattern)
    return unless output

    identifiers = output.lines.map(&:strip).reject(&:empty?)
    return if identifiers.empty? || !identifiers.all? { |identifier| pattern.match?(identifier) }

    identifiers.map(&:downcase).uniq.length
  end

  def self.collect(racadm)
    inventory = versions(query(racadm, 'getversion'))
    storage = controllers(query(racadm, 'storage', 'get', 'controllers', '-o', '-p', 'Name,FirmwareVersion'))
    inventory['storage_controllers'] = storage unless storage.empty?

    physical = disk_count(query(racadm, 'storage', 'get', 'pdisks'), /\ADisk\.(?!Virtual\.)[[:alnum:].:_-]+\z/i)
    virtual = disk_count(query(racadm, 'storage', 'get', 'vdisks'), /\ADisk\.Virtual\.[[:alnum:].:_-]+\z/i)
    inventory['physical_disk_count'] = physical if physical
    inventory['virtual_disk_count'] = virtual if virtual
    inventory unless inventory.empty?
  end
end

Facter.add(:dice_dell) do
  confine kernel: 'Linux'
  setcode do
    if DiceDellFact.poweredge?
      racadm = DiceDellFact::RACADM_PATHS.find { |path| File.file?(path) && File.executable?(path) }
      DiceDellFact.collect(racadm) if racadm
    end
  end
end
