# @summary Configure the DICE Yum repository for an opted-in EL7 or EL9 client.
# @param gpg_key URI of the trusted RPM signing key shipped to this client.
# @param enabled Enable the repo during ordinary Yum or DNF transactions.
class profile::dice_yum_repo::client (
  Pattern[/\Afile:\/\/\/[A-Za-z0-9._\/-]+\z/] $gpg_key,
  Boolean $enabled = false,
) {
  $major = $facts['os']['release']['major']
  if $facts['os']['family'] != 'RedHat' or $major !~ /^(7|9)$/ {
    fail('profile::dice_yum_repo::client requires EL7 or EL9')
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
