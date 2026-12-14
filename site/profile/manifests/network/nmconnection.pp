# profile/manifests/network/nmconnection.pp
class profile::network::nmconnection {
  $node_info = lookup('site::node_info', Hash, 'first', {})
  $network   = $node_info.dig('network') ? {
    undef   => {},
    default => $node_info.dig('network'),
  }

  if $facts['os']['family'] == 'RedHat'
    and $facts['os']['release']['major'] == '9'
    and $node_info['managed_network'] == true
    and $network.dig('connection') {
    $filename = "${network['connection']}.nmconnection"
    $keyfile_uuids = $facts['dice_nm_keyfile_uuids']
    $detected_uuid = $keyfile_uuids ? {
      Hash    => $keyfile_uuids[$filename],
      default => false,
    }
    $uuid = $network['uuid'] ? {
      undef   => $detected_uuid,
      default => $network['uuid'],
    }

    if $uuid == false {
      warning("Skipping NetworkManager profile ${filename}: the existing keyfile UUID could not be verified")
    } else {
      $defaults = lookup('site::network_defaults', Hash, 'first', {})
      profile::network::nminterface { $network['connection']:
        ipv4        => $network['ipv4'],
        ipv6        => $network.dig('ipv6'),
        uuid        => $uuid,
        gateway4    => $network.dig('gateway4') ? {
          undef   => $defaults['gateway4'],
          default => $network['gateway4'],
        },
        gateway6    => $network.dig('gateway6') ? {
          undef   => $defaults['gateway6'],
          default => $network['gateway6'],
        },
        mtu         => $network.dig('mtu') ? {
          undef   => $defaults['mtu'],
          default => $network['mtu'],
        },
        dns4        => $network.dig('dns4') ? {
          undef   => $defaults['dns4'],
          default => $network['dns4'],
        },
        dns6        => $network.dig('dns6') ? {
          undef   => $defaults['dns6'],
          default => $network['dns6'],
        },
        ipv6_prefix => $network.dig('ipv6_prefix') ? {
          undef   => $defaults.dig('ipv6_prefix'),
          default => $network['ipv6_prefix'],
        },
      }
    }
  }
}
