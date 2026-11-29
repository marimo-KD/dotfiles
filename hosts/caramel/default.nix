{ pkgs, ... }:
{
  imports = [ ];
  users.users.marimo = {
    home = "/Users/marimo";
    shell = pkgs.zsh;
  };
  system.stateVersion = 5;
  ids.gids.nixbld = 350;
  networking = {
    hostName = "malus";
    computerName = "malus";
    knownNetworkServices = [
      "Wi-Fi"
      "USB 10/100/1000 LAN"
      "Thunderbolt Bridge"
    ];
  };

  documentation.enable = false;

  nixpkgs.config.allowUnfree = true;

  programs.zsh.enable = true;
  environment.shells = [ pkgs.zsh ];

  nix = {
    optimise.automatic = true;
    settings = {
      trusted-users = [ "marimo" ];
      experimental-features = "nix-command flakes";
    };
  };

  fonts.packages = with pkgs; [
  ];
}
