{
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./workstation.nix

    ./features/agents
    ./features/agents/herdr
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

  # Keep interactive Zsh aliases out of Claude's Bash tool.
  programs.claude-code.settings.env.CLAUDE_CODE_SHELL = "${pkgs.bashInteractive}/bin/bash";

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
