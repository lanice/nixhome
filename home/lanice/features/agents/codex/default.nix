{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  daemon = "${lib.getExe config.programs.codex.package} app-server daemon";
  # Keep the replacement daemon outside the Home Manager service.
  userSession = lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
    ${pkgs.systemd}/bin/systemd-run --user --quiet --collect \
      --service-type=exec --property=ExitType=cgroup --setenv=CODEX_HOME \
  '';
in {
  programs.codex = {
    enable = true;
    package = llm-agents.codex;

    inherit (config.agents) context;
  };

  home.activation.syncCodexDaemon = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if ${daemon} version 2>/dev/null | ${lib.getExe pkgs.jq} -e '
      .status == "running" and .backend != null and .cliVersion != .appServerVersion
    ' >/dev/null; then
      run ${userSession}${daemon} update --from-cli --yes
    fi
  '';
}
