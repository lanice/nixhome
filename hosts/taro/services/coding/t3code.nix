{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  # Server output only; no bundled agents (the coding profile provides them).
  package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.t3code.override {providerPackages = [];};
  account = config.users.users.coding;
  inherit (account) home;
  pub = config.homelab.published.t3code;
  agenixServices = lib.optional (config.systemd.sysusers.enable || config.services.userborn.enable) "agenix-install-secrets.service";
in {
  # t3 CLI for pairing/admin.
  users.users.coding.packages = [package];

  systemd.tmpfiles.rules = [
    "d ${home}/.t3 0700 coding coding -"
    "d ${home}/.codex 0700 coding coding -"
  ];

  systemd.services.t3code = {
    description = "T3 Code remote coding environment";
    wantedBy = ["multi-user.target"];
    after = ["network.target" "home-manager-coding.service"] ++ agenixServices;
    wants = ["home-manager-coding.service"];
    requires = agenixServices;
    path = [
      "/etc/profiles/per-user/coding"
      "${home}/.nix-profile"
      "/run/current-system/sw"
    ];
    environment = {
      HOME = home;
      SHELL = lib.getExe account.shell;
      T3CODE_TELEMETRY_ENABLED = "false";
    };
    serviceConfig = {
      User = "coding";
      Group = "coding";
      Slice = "user-${toString account.uid}.slice";
      WorkingDirectory = "${home}/workspaces";
      Restart = "always";
      RestartSec = 5;
      UMask = "0077";
      NoNewPrivileges = true;
      OOMPolicy = "continue";
      TasksMax = 4096;
      ExecStart = "${package}/bin/t3 serve --host 127.0.0.1 --port ${toString pub.proxyTo} --base-dir ${home}/.t3";
      KillMode = "mixed";
    };
  };

  homelab.published.t3code = {
    proxyTo = 3773;
    reachable = "tailnet";
  };
}
