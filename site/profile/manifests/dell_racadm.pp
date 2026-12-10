# @summary Install the versioned Dell local RACADM RPMs on eligible PowerEdge hosts.
# @param rpm_root Administrative shared directory containing el7 and el9 subdirectories.
class profile::dell_racadm (
  String[1] $rpm_root = '/dice/admin/packages/dell/racadm',
) {
  $major = $facts['os']['release']['major']
  if $facts['os']['family'] != 'RedHat'
    or $facts['os']['architecture'] != 'x86_64'
    or $facts['is_virtual'] != false
    or $facts.dig('dmi', 'product', 'name') !~ /^(?i:PowerEdge)\b/
    or $major !~ /^(7|9)$/ {
    fail('profile::dell_racadm requires a physical Dell PowerEdge on EL7 or EL9 x86_64')
  }

  $builds = {
    '7' => {
      'version' => '10.1.0.0-4566.18291.el7',
      'sha256'  => {
        'srvadmin-argtable2' => '1f954c28132e109e0a48e055e59481ed1f91c52ef996934ff554fa7a4da64707',
        'srvadmin-hapi'      => '29a71b16fc30b85b170eef2cf08396e77e7e8f73d51300941309bb3d9e4313f5',
        'srvadmin-idracadm7' => '579cdd6898d0b97e600bc227389f6e6b30bca4f6ab36aeeb35105cf4ea4a4346',
      },
    },
    '9' => {
      'version' => '10.3.0.0-4945.19750.el9',
      'sha256'  => {
        'srvadmin-argtable2' => '9909fb6adee4f8647f91213294036154b079cd77ed9ab1cbb756c3d470f1c96a',
        'srvadmin-hapi'      => '9a934839bf1761f276cdd82bff12e9089b2c10dab784eb6a062a82fe3ef62aa5',
        'srvadmin-idracadm7' => '52cb5cf8bd088c4e704d6cefd52331eb5c08f160c9693c43a8a8e600df4fd5a9',
      },
    },
  }
  $build = $builds[$major]
  $version = $build['version']
  $cache_dir = '/var/cache/dice-racadm'

  file { $cache_dir:
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0700',
  }

  ensure_packages(['dmidecode', 'openssl'])

  $build['sha256'].each |String $package, String $digest| {
    $filename = "${package}-${version}.x86_64.rpm"
    $cached_rpm = "${cache_dir}/${filename}"

    file { $cached_rpm:
      ensure         => file,
      source         => "${rpm_root}/el${major}/${filename}",
      owner          => 'root',
      group          => 'root',
      mode           => '0600',
      checksum       => sha256,
      checksum_value => $digest,
      require        => File[$cache_dir],
    }

    package { $package:
      ensure   => $version,
      provider => rpm,
      source   => $cached_rpm,
      require  => File[$cached_rpm],
    }
  }

  Package['dmidecode', 'openssl', 'srvadmin-argtable2', 'srvadmin-hapi']
  -> Package['srvadmin-idracadm7']

  service { 'instsvcdrv':
    ensure  => running,
    enable  => true,
    require => Package['srvadmin-idracadm7'],
  }
}
