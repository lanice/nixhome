{
  imports = [
    ./common
    ./tooling.nix
    ./claude-code
    ./codex
    ./omp
    ./pi
    ./t3code
  ];

  agents.tooling.media.enable = true;
}
