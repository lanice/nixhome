{
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./workstation.nix

    ./features/agents
    ./features/agents/herdr
    ./features/cli/zellij
    ./features/cli/zsh.nix
    ./features/maestral
    ./features/desktop/vscode
    ./features/desktop/alacritty
    ./features/desktop/wezterm
    ./features/desktop/matrix

    ./features/desktop/cosmic
    ./features/desktop/gnome

    ./themes/catppuccin-macchiato
  ];

  browser.default = "firefox";

  home = {
    packages = with pkgs; [
      discord
      karere
      spotify
      xournalpp
      auth0-cli
      awscli2
      quickemu
      ryubing
    ];

    stateVersion = lib.mkDefault "23.05"; # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  };
}
