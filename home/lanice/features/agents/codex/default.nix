{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  # Local bump: upstream's update job times out on codex.
  codex = assert lib.assertMsg (lib.versionOlder llm-agents.codex.version "0.177.3")
  "llm-agents ships codex ${llm-agents.codex.version}; drop the local override in home/lanice/features/agents/codex";
    llm-agents.codex.override {
      versionData =
        lib.importJSON "${inputs.llm-agents}/packages/codex/hashes.json"
        // {
          version = "0.177.3";
          hash = "sha256-+F6+o65JDjYEDPFZ0GNbDdnQuarpK1mVULhpjVS+3P0=";
          cargoHash = "sha256-4XOkig02TrRv/AKcyG9YHr28cKuBEi1SM35sNDNWlzA=";
        };
    };
  daemon = "${lib.getExe config.programs.codex.package} app-server daemon";
  # Keep the replacement daemon outside the Home Manager service.
  userSession = lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
    ${pkgs.systemd}/bin/systemd-run --user --quiet --collect \
      --service-type=exec --property=ExitType=cgroup --setenv=CODEX_HOME \
  '';
in {
  programs.codex = {
    enable = true;
    package = codex;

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
