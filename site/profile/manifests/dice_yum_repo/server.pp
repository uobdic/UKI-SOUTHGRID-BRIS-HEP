# @summary Serve the DICE RPM repository from the local STS software filesystem.
# @param publish_port Host port. The default serves a local preview.
# @param bind_ipv4 Host IPv4 address, or 'all' for Docker's dual-stack publication.
class profile::dice_yum_repo::server (
  Integer[1, 65535] $publish_port = 18080,
  Variant[Stdlib::IP::Address::V4::Nosubnet, Enum['all']] $bind_ipv4 = '127.0.0.1',
) {
  if $trusted['certname'] != 'sts.dice.priv' {
    fail('profile::dice_yum_repo::server is reserved for sts.dice.priv')
  }

  include systemd
  stdlib::ensure_packages(['createrepo_c'])

  $publication = $bind_ipv4 ? {
    'all'   => "${publish_port}:80",
    default => "${bind_ipv4}:${publish_port}:80",
  }

  systemd::unit_file { 'dice-yum-repo.service':
    content => epp('profile/etc/systemd/dice-yum-repo.service.epp', {
        'publication' => $publication,
    }),
    enable  => true,
    active  => true,
  }
}
