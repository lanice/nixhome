{
  inputs,
  lib,
  osConfig,
  pkgs,
  ...
}: {
  imports = [
    inputs.self.homeManagerModules.agents
    inputs.self.homeManagerModules.omp
    inputs.self.homeManagerModules.pi
    ../../../../home/lanice/features/agents/common
    ../../../../home/lanice/features/agents/claude-code
    ../../../../home/lanice/features/agents/codex
    ../../../../home/lanice/features/agents/omp
    ../../../../home/lanice/features/agents/pi
    ../../../../home/lanice/features/agents/herdr
    ../../../../home/lanice/features/cli/fish/herdr-cursor.nix
    ../../../../home/lanice/features/cli/git-core.nix
  ];

  agents.context = ''
    This is a headless NixOS system.
  '';

  home = {
    username = osConfig.users.users.coding.name;
    homeDirectory = osConfig.users.users.coding.home;
    stateVersion = "26.05";

    packages = with pkgs; [
      herdr-core
      nodejs
      pnpm
      bun
      bashInteractive
      coreutils
      findutils
      gnugrep
      gnused
      gawk
      diffutils
      gnutar
      gzip
      zip
      unzip
      curl
      openssh
      procps
      ripgrep
      fd
      dua
      duf
      jq
      gh
      helix
    ];
  };

  programs.bash = {
    enable = true;
    # HM's failed test leaves $?=1 for hc's `ssh coding-taro exit`, even with `return 0`.
    bashrcExtra = assert lib.assertMsg (lib.hasInfix "[[ $- == *i* ]] || return\n" (builtins.readFile "${inputs.home-manager}/modules/programs/bash.nix"))
    "Home Manager's Bash guard changed: retest ssh coding-taro exit and drop bashrcExtra if fixed"; ''
      case $- in *i*) ;; *) return ;; esac
    '';
    initExtra = ''
      # Fish for SSH and Rex logins; keep Bash for agents and remote commands.
      if shopt -q login_shell && [[ (-n ''${SSH_TTY:-} || -n ''${REX_SESSION:-}) && -z ''${BASH_EXECUTION_STRING+x} ]]; then
        exec ${pkgs.fish}/bin/fish --login
      fi
    '';
  };

  # Fish for hc's shells.
  xdg.configFile."herdr-core/config.toml".text = ''
    shell = ["${pkgs.fish}/bin/fish"]
  '';

  # Fish in herdr panes; account shell stays Bash.
  # Custom commands run on the endpoint server, so mirror the client's binding here.
  xdg.configFile."herdr/config.toml".text = ''
    [terminal]
    default_shell = "${pkgs.fish}/bin/fish"

    [keys]
    new_workspace = ""

    [[keys.command]]
    key = "prefix+shift+n"
    type = "shell"
    command = "\"$HERDR_BIN_PATH\" workspace create --cwd \"$HOME\" --focus"
    description = "new workspace in ~"
  '';

  programs.fish = {
    enable = true;
    interactiveShellInit = ''
      set -g fish_greeting
    '';
    plugins = [
      {
        name = "pure";
        src = pkgs.fishPlugins.pure.src;
      }
    ];
    shellAbbrs = {
      gs = "git status";
      gf = "git fetch";
      gp = "git pull";
      gd = "git diff";
      gco = "git checkout";
      gcan = "git commit --amend --no-edit";
      gbd = "git branch -D";

      p = "pnpm";
    };
  };

  programs.eza.enable = true;
}
