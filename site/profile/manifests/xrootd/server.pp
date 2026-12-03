# Configure XRootD storage servers and manage shared storage on io02.
class profile::xrootd::server {
  class { 'profile::xrootd':
    role => 'server',
  }

  # Apply shared CephFS directory metadata from one host.
  if $trusted['certname'] == 'io02.phy.bris.ac.uk' {
    file { '/xrootd/cms':
      ensure  => directory,
      owner   => 'xrootd',
      group   => 'cms',
      mode    => '2750',
      require => Mount['/xrootd'],
    }
  }
}
