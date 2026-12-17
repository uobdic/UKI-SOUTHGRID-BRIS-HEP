# Apply at the next module load. Reloading KVM would disrupt running guests.
class profile::security::disable_nested_kvm {
  if $facts['kernel'] == 'Linux' and $facts['is_virtual'] == false {
    file { '/etc/modprobe.d/disable-nested-kvm.conf':
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => @("CONFIG"),
        options kvm_amd nested=0
        options kvm_intel nested=0
        | CONFIG
    }

    if $facts['dice_nested_kvm'] =~ Array {
      $facts['dice_nested_kvm'].each |$driver| {
        warning("Nested virtualisation is still enabled for ${driver}. Schedule a hypervisor reboot and verify the running module.")
      }
    }
  }
}
