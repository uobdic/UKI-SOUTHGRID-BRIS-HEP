# @summary Configure the DICE Yum repository for an opted-in EL7 or EL9 client.
# @param gpg_key Local signing-key URI. The default Dell key is shipped with this profile.
# @param enabled Enable the repo during ordinary Yum or DNF transactions.
class profile::dice_yum_repo::client (
  Pattern[/\Afile:\/\/\/[A-Za-z0-9._\/-]+\z/] $gpg_key = 'file:///etc/pki/rpm-gpg/RPM-GPG-KEY-Dell',
  Boolean $enabled = false,
) {
  $major = $facts['os']['release']['major']
  if $facts['os']['family'] != 'RedHat' or $major !~ /^(7|9)$/ {
    fail('profile::dice_yum_repo::client requires EL7 or EL9')
  }

  if $gpg_key == 'file:///etc/pki/rpm-gpg/RPM-GPG-KEY-Dell' {
    file { '/etc/pki/rpm-gpg/RPM-GPG-KEY-Dell':
      ensure => file,
      owner  => 'root',
      group  => 'root',
      mode   => '0644',
      source => 'puppet:///modules/profile/etc/pki/rpm-gpg/RPM-GPG-KEY-Dell',
      before => Yumrepo['dice'],
    }
  }

  yumrepo { 'dice':
    ensure      => present,
    descr       => 'DICE Yum repository',
    baseurl     => "http://sts.dice.priv/${major}/Everything/\$basearch/",
    enabled     => $enabled ? {
      true  => 1,
      false => 0,
    },
    gpgcheck    => 1,
    gpgkey      => $gpg_key,
    target      => '/etc/yum.repos.d/dice.repo',
  }
}
