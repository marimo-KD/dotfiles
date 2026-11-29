{ pkgs, inputs, secrets, ... }:
{
  home = rec {
    username = "marimo";
    homeDirectory = "/Users/${username}";
    stateVersion = "23.11";
  };
  programs.home-manager.enable = true;
  imports = [
    ./programs/bash
    ./programs/bat
    ./programs/carapace
    ./programs/codex
    ./programs/direnv
    ./programs/fd
    ./programs/fzf
    ./programs/ghostty
    ./programs/git
    ./programs/gpg
    ./programs/ripgrep
    ./programs/starship
    ./programs/zoxide
    ./programs/zsh
  ];
  home.packages = with pkgs; [
    inputs.neovim.packages.${pkgs.stdenv.system}.default
    tdf
    gnuplot
    lean4
  ];
  sshAuthSock.initialization.bash = "export SSH_AUTH_SOCK=$HOME/Library/Containers/com.bitwarden.desktop/Data/.bitwarden-ssh-agent.sock";
}
