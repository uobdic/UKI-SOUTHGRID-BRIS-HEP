# Install HTCondor from the official EL9 release repository.
class profile::htcondor::packages (
  String[1] $version = 'present',
) {
  # Official release RPM: ships /etc/yum.repos.d/htcondor.repo and the GPG key.
  package { 'htcondor-release':
    ensure   => present,
    provider => 'rpm',
    source   => 'https://htcss-downloads.chtc.wisc.edu/repo/24.x/htcondor-release-current.el9.noarch.rpm',
  }

  package { 'condor':
    ensure  => $version,
    require => Package['htcondor-release'],
  }
}
