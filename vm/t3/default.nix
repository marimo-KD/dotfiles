{ ... }:

{
  networking = {
    hostName = "t3";
    useDHCP = false;
  };

  microvm = {
    hypervisor = "qemu";
    vcpu = 2;
    mem = 6144;

    # Phase 5: boot without a NIC, host shares or persistent disks.
    interfaces = [ ];
    shares = [ ];
    volumes = [ ];
  };

  # Report successful guest userspace startup on QEMU's serial console.
  systemd.services.t3-boot-check = {
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      test -d /nix/store
      set -- /sys/class/net/*
      test "$#" -eq 1
      test "$1" = /sys/class/net/lo
      echo "t3: userspace ready (offline)" > /dev/console
    '';
  };

  time.timeZone = "Asia/Tokyo";
  system.stateVersion = "26.05";
}
