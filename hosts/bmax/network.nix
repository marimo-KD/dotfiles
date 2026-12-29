{ config, lib, ... }:
let
  services = import ./containers/services.nix { inherit lib; };
  all = builtins.attrValues services;
  online = builtins.filter (s: s.internet) all;
  mirrors = builtins.filter (s: s.mirrorSSH or false) all;
  external = "enp2s0";
  dns = builtins.filter (addr: !(lib.hasInfix ":" addr)) config.networking.nameservers;
  rules = list: f: lib.concatMapStringsSep "\n" f list;
  interfaces = lib.concatMapStringsSep ", " (s: ''"${s.interface}"'') all;
  zone = "vpn.aegagropila.org";
in
{
  assertions = [
    {
      assertion = lib.allUnique (map (s: s.id) all);
      message = "Duplicate container ID. Set id explicitly on the new service in containers/services.nix.";
    }
    {
      assertion = lib.all (s: builtins.isInt s.id && s.id >= 1 && s.id <= 254
        && lib.stringLength s.interface <= 15) all;
      message = "Container IDs must be 1..254 and ve-<name> must fit in 15 bytes.";
    }
  ];

  containers = lib.mapAttrs (_: s: {
    privateNetwork = true;
    inherit (s) hostAddress localAddress;
    config = {
      networking = {
        useHostResolvConf = false;
        nameservers = dns;
        enableIPv6 = false;
        firewall.interfaces.eth0.allowedTCPPorts = lib.optional (s ? port) s.port;
      };
    };
  }) services;

  systemd.services = lib.mapAttrs' (name: _: lib.nameValuePair "container@${name}" {
    requires = [ "nftables.service" ];
    after = [ "nftables.service" ];
  }) services;

  services.nginx.virtualHosts = lib.mapAttrs' (_: s:
    lib.nameValuePair "${s.domain}.${zone}" {
      forceSSL = true;
      useACMEHost = zone;
      locations."/" = {
        proxyPass = "http://${s.localAddress}:${toString s.port}";
        proxyWebsockets = true;
      };
    }
  ) (lib.filterAttrs (_: s: s ? domain) services);

  networking.nat = {
    enable = online ++ mirrors != [ ];
    externalInterface = external;
    internalInterfaces = map (s: s.interface) (online ++ mirrors);
  };

  networking.nftables.tables.bmax_containers = {
    family = "inet";
    content = ''
      chain prerouting {
        type filter hook prerouting priority raw;
        iifname { ${interfaces} } meta nfproto != ipv4 drop
        ${rules all (s: ''
          iifname "${s.interface}" ip saddr != ${s.localAddress} drop
        '')}
      }

      chain input {
        type filter hook input priority -10;
        iifname { ${interfaces} } ct direction reply ct state established accept
        iifname { ${interfaces} } counter drop
      }

      chain forward {
        type filter hook forward priority -10;
        oifname { ${interfaces} } ct direction reply ct state { established, related } accept

        # Explicit peer access precedes the private network deny rule.
        ${rules all (src: rules src.allow (peer:
          let dst = services.${peer.service}; in ''
            iifname "${src.interface}" oifname "${dst.interface}" ip daddr ${dst.localAddress} tcp dport ${toString peer.port} ct state { new, established } accept
          ''
        ))}

        iifname { ${interfaces} } ip daddr {
          10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16,
          100.64.0.0/10, 169.254.0.0/16
        } counter drop

        # Mirror clients get DNS and outbound SSH after the private-address deny.
        ${rules mirrors (s: ''
          iifname "${s.interface}" oifname "${external}" ip daddr { ${lib.concatStringsSep ", " dns} } meta l4proto { tcp, udp } th dport 53 ct state { new, established } counter accept
          iifname "${s.interface}" oifname "${external}" tcp dport 22 ct state { new, established } counter accept
        '')}
        ${rules online (s: ''
          iifname "${s.interface}" oifname "${external}" ct state { new, established } accept
        '')}
        iifname { ${interfaces} } counter drop
        oifname { ${interfaces} } counter drop
      }
    '';
  };
}

