{
  lib,
  pkgs,
  inputs,
  ...
}: {
  imports = [
    ./neofetch
    ./fish
    ./bash.nix
    ./bat.nix
    ./broot.nix
    ./btop.nix
    ./git.nix
    ./starship.nix
  ];

  home.packages = with pkgs; [
    inputs.tokenscope.packages.${pkgs.stdenv.hostPlatform.system}.tokenscope

    # Rust CLI tools
    bottom # System viewer
    dua # Disk Usage Analyzer
    fd # Better find
    ripgrep # Better grep
    duf # Better df
    dust # A more intuitive version of du in rust

    htop
    jq
    lazygit

    # nixComponents_git moved past devenv's Nix 2.35 fork. Fixed by nixpkgs#607650.
    (assert lib.assertMsg (lib.hasInfix "nixVersions.nixComponents_git" (builtins.readFile "${pkgs.path}/pkgs/by-name/de/devenv/package.nix"))
      "nixpkgs fixed devenv: drop the override in home/lanice/features/cli/default.nix";
        devenv.override {
          nixVersions = nixVersions // {nixComponents_git = nixVersions.nixComponents_2_35;};
        })

    alejandra # Nix formatter
  ];

  xdg.configFile."tokenscope/config.json".text = builtins.toJSON {
    server = "https://tokenscope.lanice.dev";
  };

  programs.nix-index.enable = true;
  programs.nix-index-database.comma.enable = true;

  programs.eza.enable = true; # Adds aliases for ls,ll,la,lt,lla
  programs.zoxide.enable = true;
  programs.navi.enable = true;

  programs.atuin = {
    enable = true;
    flags = ["--disable-up-arrow"];
    settings = {
      enter_accept = true;
      records = true;
    };
  };

  programs.neovim = {
    enable = true;
    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;
    extraConfig = "colorscheme gruvbox";
    plugins = with pkgs.vimPlugins; [
      vim-nix
      gruvbox
    ];
    withRuby = false;
    withPython3 = true;
  };

  programs.tealdeer = {
    enable = true;
    settings = {
      display = {
        compact = false;
        use_pager = false;
      };
      updates = {auto_update = true;};
    };
  };

  programs.rbw = {
    enable = true;
    settings.email = (import (inputs.nixhome-private + "/contacts.nix")).bitwarden;
    settings.pinentry = pkgs.pinentry-tty;
  };

  programs = {
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
  };
}
