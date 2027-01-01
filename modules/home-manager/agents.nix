{
  lib,
  config,
  osConfig,
  pkgs,
  ...
}: let
  cfg = config.agents;
in {
  # Merged from platform/host modules; feeds claude-code, codex, omp and pi.
  options.agents.context = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Global context shared by all coding agents.";
  };

  options.agents.worktreeDir = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "/home/lanice/dev/worktrees";
    description = "Where agents put ad-hoc git worktrees (as <dir>/<repo>/<branch>, slashes in branch become dashes). Null: no instruction.";
  };

  config.agents.context = lib.mkMerge [
    # Agents otherwise guess the host (e.g. sencha vs longjing).
    (lib.mkBefore ''
      You are running on host `${osConfig.networking.hostName}`.
    '')
    (lib.mkIf pkgs.stdenv.hostPlatform.isLinux (lib.mkAfter ''
      Use `#!/usr/bin/env bash` for Bash scripts.
      For missing tools, use `nix shell nixpkgs#<pkg> -c <cmd>`.
    ''))
    (lib.mkIf (cfg.worktreeDir != null) (lib.mkAfter ''
      Create ad-hoc git worktrees under ${cfg.worktreeDir}/<repo>/<name>, never next to the repo or in /tmp. <name> is a single directory: the branch name with every `/` replaced by `-` (branch `research/dev-tools` -> `<repo>/research-dev-tools`).
    ''))
  ];
}
