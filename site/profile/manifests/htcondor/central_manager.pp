# Manage site configuration for the HTCondor central manager.
class profile::htcondor::central_manager (
  Optional[String[1]] $manager_hostname = undef,
  Boolean $manage_fairshares = false,
) {
  if $manager_hostname != undef {
    file { '/etc/condor/config.d/01-central-manager.config':
      ensure  => file,
      content => epp('profile/etc/condor/01-central-manager.config.epp', {
        'manager_hostname' => $manager_hostname,
      }),
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      notify  => Exec['/usr/sbin/condor_reconfig'],
    }
  }

  if $manage_fairshares {
    file { '/etc/condor/config.d/11_fairshares.config':
      ensure => file,
      source => 'puppet:///modules/profile/etc/condor/config.d/11_fairshares.config',
      owner  => 'root',
      group  => 'root',
      mode   => '0644',
      notify => Exec['/usr/sbin/condor_reconfig'],
    }
  }
}
