# Disable hardware-assisted virtualisation inside Linux guests.
class profile::security::disable_guest_kvm {
  # is_virtual also covers containers, which share their host's kernel.
  $guest_types = ['kvm', 'qemu', 'vmware', 'xen', 'xenhvm', 'xenu', 'hyperv', 'virtualbox']
  if $facts['kernel'] == 'Linux' and $facts['is_virtual'] == true and $facts['virtual'] in $guest_types {
    file { '/etc/modprobe.d/disable-kvm.conf':
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => @("CONFIG"),
        blacklist kvm_amd
        blacklist kvm_intel
        install kvm_amd /bin/false
        install kvm_intel /bin/false
        | CONFIG
    }

    # Check every run so a previously busy guest converges once its VMs stop.
    exec { 'disable guest KVM modules':
      provider => shell,
      path     => ['/usr/sbin', '/usr/bin', '/sbin', '/bin'],
      onlyif   => 'test -d /sys/module/kvm_amd || test -d /sys/module/kvm_intel || test -e /dev/kvm',
      command  => @(SHELL),
        set -eu
        for module in kvm_amd kvm_intel; do
          if [ -d "/sys/module/$module" ]; then
            if ! grep -qx 0 "/sys/module/$module/refcnt"; then
              echo "$module is in use or its reference count is unavailable" >&2
              exit 1
            fi
          fi
        done
        if [ -e /dev/kvm ] && command -v fuser >/dev/null && fuser -s /dev/kvm; then
          echo '/dev/kvm is in use' >&2
          exit 1
        fi
        for module in kvm_amd kvm_intel; do
          if [ -d "/sys/module/$module" ]; then
            modprobe -r "$module"
            test ! -d "/sys/module/$module"
          fi
        done
        if [ -e /dev/kvm ]; then
          echo '/dev/kvm still exists after disabling guest KVM' >&2
          exit 1
        fi
        | SHELL
      require  => File['/etc/modprobe.d/disable-kvm.conf'],
    }
  }
}
