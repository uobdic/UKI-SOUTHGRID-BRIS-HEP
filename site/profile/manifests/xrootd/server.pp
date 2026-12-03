# Configure XRootD storage servers and manage shared storage on io02.
class profile::xrootd::server {
  class { 'profile::xrootd':
    role => 'server',
  }

  # Apply shared CephFS directory metadata from one host.
  if $trusted['certname'] == 'io02.phy.bris.ac.uk' {
    $vo_groups = [
      'alice', 'atlas', 'cms', 'dteam', 'dune', 'gridpp',
      'ilc', 'lsst', 'lz', 'mu3e', 'ops', 'wlcg',
    ]

    $vo_groups.each |String $vo| {
      file { "/xrootd/${vo}":
        ensure  => directory,
        owner   => 'xrootd',
        group   => $vo,
        mode    => '2750',
        require => [Mount['/xrootd'], User['xrootd'], Group[$vo]],
      }
    }
  }
}
