{
  inputs,
  pkgs,
  ...
}: let
  system = pkgs.stdenv.hostPlatform.system;
in {
  imports = [
    inputs.agenix.homeManagerModules.age
    ./global

    ./features/cli/ssh.nix
    ./features/cli/forgejo.nix
    ./features/cli/fabric.nix
    ./features/cli/typst.nix
    ./features/cli/webdev.nix

    ./features/email
    ./features/distrobox
    ./features/desktop/firefox
    ./features/desktop/zen
    ./features/desktop/zed
    ./features/desktop/ghostty
    ./features/desktop/office
  ];

  home = {
    sessionVariables = {
      EDITOR = "hx";
      TERMINAL = "ghostty";
    };

    packages = with pkgs; [
      slack
      telegram-desktop
      zoom-us
      google-chrome
      obsidian
      gimp
      lumen

      inputs.dbosctl.packages.${system}.default
      sxiv
      xrandr
      python3
      terraform
      inputs.colmena.packages.${system}.colmena
      prismlauncher
      seventeenlands
      filezilla
      jellyfin-desktop
      feishin
      kooha
      inputs.kenku-fm.packages.${system}.kenku-fm-experimental
    ];
  };
}
