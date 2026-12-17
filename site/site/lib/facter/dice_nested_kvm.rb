# Report enabled nesting from the running modules, independently of modprobe policy.
Facter.add(:dice_nested_kvm) do
  confine kernel: 'Linux', is_virtual: false
  setcode do
    %w[kvm_amd kvm_intel].select do |driver|
      path = "/sys/module/#{driver}/parameters/nested"
      File.file?(path) && %w[1 Y].include?(File.read(path).strip.upcase)
    end
  end
end
