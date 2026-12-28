{ config, lib, ... }:

let
  hostAddress = "10.100.1.1";
  localAddress = "10.100.1.2";

  internalInterface = "ve-t3";
  externalInterface = "enp2s0";

  dns = builtins.filter
    (addr: !(lib.hasInfix ":" addr))
    config.networking.nameservers;
in
{
  networking.nat = {
    enable = true;
    inherit externalInterface;
    internalInterfaces = [ internalInterface ];
  };

  networking.nftables.tables.t3 = {
    family = "inet";
    content = ''
      chain prerouting {
        type filter hook prerouting priority raw;

        iifname "${internalInterface}" meta nfproto != ipv4 drop
        iifname "${internalInterface}" ip saddr != ${localAddress} drop
      }

      chain input {
        type filter hook input priority -10;

        iifname "${internalInterface}" ct direction reply ct state established accept
        iifname "${internalInterface}" counter drop
      }

      chain forward {
        type filter hook forward priority -10;

        iifname "${internalInterface}" ip daddr {
          10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16
        } counter drop

        iifname "${internalInterface}" oifname "${externalInterface}" ct state { new, established } accept
        iifname "${internalInterface}" counter drop

        oifname "${internalInterface}" ct state { established, related } accept
        oifname "${internalInterface}" counter drop
      }
    '';
  };

  systemd.services."container@t3" = {
    requires = [ "nftables.service" ];
    after = [ "nftables.service" ];

    serviceConfig = {
      MemoryMax = "6G";
      CPUQuota = "200%";
      TasksMax = 1024;
    };
  };

  containers.t3 = {
    autoStart = true;
    privateUsers = "pick";
    privateNetwork = true;

    inherit hostAddress localAddress;

    config = { pkgs, ... }: {
      system.stateVersion = "26.05";

      networking = {
        useHostResolvConf = false;
        nameservers = dns;
        enableIPv6 = false;
      };

      users.groups.t3 = { };

      users.users.t3 = {
        isSystemUser = true;
        group = "t3";
        home = "/var/lib/t3";
        shell = "${pkgs.shadow}/bin/nologin";
      };

    };
  };
}
