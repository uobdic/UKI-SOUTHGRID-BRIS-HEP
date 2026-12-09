# Class for installing HEP_OSlibs
class profile::heposlibs {
  $package_name = 'HEP_OSlibs'

  include profile::wlcg_repo

  $install_options = ($facts['os']['name'] == 'Rocky' and $facts['os']['release']['major'] == '9') ? {
    true    => ['--enablerepo=crb'],
    default => undef,
  }

  package { $package_name:
    ensure          => present,
    install_options => $install_options,
    require         => Package['wlcg-repo'],
  }
}
