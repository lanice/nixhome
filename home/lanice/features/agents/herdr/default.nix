{
  config,
  lib,
  pkgs,
  ...
}: let
  pi = config.programs.pi-coding-agent;
in {
  home.packages = [pkgs.herdr-core];

  home.file = lib.mkIf pi.enable {
    "${pi.configDir}/extensions/herdr-pi-cursor.ts".source = ./pi-cursor.ts;
  };
}
