{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.homelab.backup;
  dataDir = "/data/backups/restic";
  port = 8000;
  # rest-server applies this quota to the whole --path, not each repo.
  maxSizeBytes = 1024 * 1024 * 1024 * 1024;
  passwords = import ./backup-passwords.nix {inherit config lib;};
  monitorConfig = pkgs.writeText "restic-monitor.json" (builtins.toJSON {
    inherit dataDir maxSizeBytes;
    passwordFiles = lib.genAttrs cfg.landingRepos passwords.landing;
  });
in {
  options.homelab.backup.landingRepos = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [];
    description = "Landing repository names created locally and processed by the offsite chain.";
  };

  config = {
    homelab.backup.landingRepos = [
      "sencha"
      "longjing"
      "forgejo"
      "mail-archive"
      "boba"
    ];

    services.restic.server = {
      enable = true;
      inherit dataDir;
      listenAddress = toString port;
      appendOnly = true;
      privateRepos = true;
      htpasswd-file = config.age.secrets.resticHtpasswd.path;
      extraFlags = [
        "--max-size"
        (toString maxSizeBytes)
      ];
    };

    systemd.services.restic-rest-server = {
      after = ["zfs-mount.service"];
      requires = ["zfs-mount.service"];
    };

    systemd.timers.restic-monitor = {
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = "*-*-* *:20:00";
        Persistent = true;
      };
    };

    systemd.services.restic-monitor = {
      description = "Check restic snapshot changes and shared landing quota";
      after = ["network-online.target"];
      wants = ["network-online.target"];
      unitConfig = {
        RequiresMountsFor = dataDir;
        OnFailure = "notify-failure@%n.service";
      };
      path = [pkgs.coreutils pkgs.msmtp pkgs.restic];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.python3}/bin/python3 ${./restic_monitor.py} ${monitorConfig}";
        StateDirectory = "restic-monitor";
        StateDirectoryMode = "0700";
        UMask = "0077";
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        NoNewPrivileges = true;
        TimeoutStartSec = "10min";
      };
    };

    systemd.tmpfiles.rules =
      map (
        name: "d ${dataDir}/${name} 0700 restic restic -"
      )
      cfg.landingRepos;

    networking.firewall.interfaces = {
      tailscale0.allowedTCPPorts = [port];
      lo.allowedTCPPorts = [port];
    };
  };
}
