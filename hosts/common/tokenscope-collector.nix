{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.fleet.tokenscopeCollector;
  common = import ./tokenscope-collector-common.nix {inherit config inputs lib pkgs;};
  inherit (common) secret;
in {
  inherit (common) options;

  config = lib.mkIf (cfg.account != null) {
    inherit (common) assertions;

    age.secrets.${secret} =
      common.credential
      // {
        owner = "root";
        group = "root";
      };

    systemd.services = common.forTools (tool: {
      description = "Collect ${tool} usage for Tokenscope";
      wants = ["network-online.target"];
      after = ["network-online.target" "tailscaled.service"];
      restartTriggers = [(builtins.hashFile "sha256" config.age.secrets.${secret}.file)];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.concatStringsSep " " (common.command {
          inherit tool;
          token = "%d/token";
          sep = " ";
        });
        LoadCredential = "token:${config.age.secrets.${secret}.path}";
        User = cfg.account;
        Group = config.users.users.${cfg.account}.group;
        StateDirectory = common.stateDirectory tool;
        StateDirectoryMode = "0700";
        UMask = "0077";
        TimeoutStartSec = "50min";
        Restart = "on-failure";
        RestartSec = "15min";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        # Keep histories and Git/worktree evidence visible but never writable.
        ProtectHome = "read-only";
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictSUIDSGID = true;
        RestrictAddressFamilies = ["AF_UNIX" "AF_INET" "AF_INET6"];
        CapabilityBoundingSet = "";
      };
    });

    systemd.timers = common.forTools (_: {
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = "hourly";
        Persistent = false;
      };
    });
  };
}
