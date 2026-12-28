{ pkgs, config, ... }:
{
  imports = [ ];
  users.users.marimo = {
    home = "/Users/marimo";
    shell = pkgs.zsh;
  };
  system.stateVersion = 5;
  ids.gids.nixbld = 350;
  networking = {
    hostName = "caramel";
    computerName = "caramel";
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

  homebrew = {
    enable = true;
    user = "marimo";
    taps = builtins.attrNames config.nix-homebrew.taps;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "zap";
    };
    casks = [
      "antigravity"
      "codex"
      "chatgpt"
      "discord"
      "firefox"
      "ghostty"
      "ik-product-manager"
      "slidepilot"
      "steam"
      "spotify"
      "thunderbird"
      "zed"
    ];
  };

  fonts.packages = with pkgs; [
  ];
}
