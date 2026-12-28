{ pkgs, ... }:

{
  networking = {
    hostName = "t3";
    useDHCP = false;
    enableIPv6 = false;
    nameservers = [ "1.1.1.1" "1.0.0.1" ];
  };

  systemd.network.networks."10-t3" = {
    matchConfig.MACAddress = "02:00:00:00:03:01";
    address = [ "10.100.1.2/30" ];
    gateway = [ "10.100.1.1" ];
    networkConfig.LinkLocalAddressing = "no";
  };

  microvm = {
    hypervisor = "qemu";
    vcpu = 2;
    mem = 6144;

    interfaces = [
      {
        type = "tap";
        id = "vm-t3";
        mac = "02:00:00:00:03:01";
      }
    ];
    shares = [ ];
    volumes = [ ];
  };

  systemd.services.t3-network-check = {
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    serviceConfig = {
      Type = "oneshot";
      StandardOutput = "journal+console";
      StandardError = "journal+console";
    };

    script = ''
      ${pkgs.curl}/bin/curl -4fsS --max-time 10 --retry 2 \
        https://example.com/ -o /dev/null

      echo "t3: DNS and HTTPS OK"

      for ip in 10.100.1.1 192.168.0.1 100.100.100.100; do
        if ${pkgs.iputils}/bin/ping -n -c 1 -W 1 "$ip"; then
          echo "t3: unexpected reply from $ip"
          exit 1
        fi
      done

      echo "t3: no internal ping replies (verify nft counters)"
    '';
  };

  time.timeZone = "Asia/Tokyo";
  system.stateVersion = "26.05";
}
