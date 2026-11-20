{
  lib,
  osConfig,
  ...
}: {
  # Merged from platform/host modules; feeds claude-code, codex, omp, opencode and pi.
  options.agents.context = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Global context shared by all coding agents.";
  };

  # Agents otherwise guess the host (e.g. sencha vs longjing).
  config.agents.context = lib.mkBefore ''
    You are running on host `${osConfig.networking.hostName}`.
  '';
}
