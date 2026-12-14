require 'facter'
require 'open3'

module DiceNmKeyfileUuids
  KEYFILE_DIRECTORY = '/etc/NetworkManager/system-connections'.freeze
  UUID_PATTERN = /\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\z/i

  def self.read_uuid(path)
    return false unless File.lstat(path).file?

    in_connection = false
    uuid = nil
    File.foreach(path, mode: 'rb') do |line|
      line = line.strip
      if line.start_with?('[')
        break if in_connection

        in_connection = line == '[connection]'
      elsif in_connection && (matched = line.match(/\Auuid[ \t]*=[ \t]*(.*)\z/))
        return false if uuid || !UUID_PATTERN.match?(matched[1])

        uuid = matched[1]
      end
    end
    uuid
  rescue SystemCallError, IOError
    false
  end

  def self.loaded_uuids
    output, status = Open3.capture2(
      { 'LC_ALL' => 'C' }, '/usr/bin/timeout', '-k', '1s', '2s',
      '/usr/bin/nmcli', '--terse', '--escape', 'no', '--fields', 'UUID,FILENAME',
      'connection', 'show', err: File::NULL
    )
    return {} unless status.success?

    output.each_line.each_with_object({}) do |line, uuids|
      uuid, path = line.chomp.split(':', 2)
      uuids[path] = uuid if path&.start_with?('/') && UUID_PATTERN.match?(uuid.to_s)
    end
  rescue SystemCallError, IOError
    {}
  end

  def self.collect(directory = KEYFILE_DIRECTORY)
    loaded = nil
    Dir.children(directory).each_with_object({}) do |filename, uuids|
      next unless filename.end_with?('.nmconnection')

      path = File.join(directory, filename)
      uuid = read_uuid(path)
      if uuid.nil?
        # NetworkManager can assign a UUID to a keyfile that omits one.
        loaded ||= loaded_uuids
        uuid = loaded.fetch(path, false)
      end
      uuids[filename] = uuid
    end
  rescue Errno::ENOENT
    {}
  rescue SystemCallError, IOError
    nil
  end
end

Facter.add(:dice_nm_keyfile_uuids) do
  confine kernel: 'Linux'
  confine do
    os = Facter.value(:os) || {}
    os['family'] == 'RedHat' && os.dig('release', 'major') == '9'
  end
  setcode { DiceNmKeyfileUuids.collect }
end
