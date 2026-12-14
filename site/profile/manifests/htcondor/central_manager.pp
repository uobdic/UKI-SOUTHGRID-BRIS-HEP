# Manage site configuration for the HTCondor central manager.
class profile::htcondor::central_manager (
  Boolean $manage_fairshares = false,
) {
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
