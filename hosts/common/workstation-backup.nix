{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  boba = (import ../fleet.nix).hosts.boba;
  host = config.networking.hostName;
  disposableDatabases = import ./disposable-agent-databases.nix {
    inherit lib;
    home = "/home/lanice";
    openCode = true;
  };
  chromiumCaches = import ./chromium-cache-excludes.nix;
  electronCaches = app: let
    profile = "/home/lanice/.config/${app}";
  in
    chromiumCaches profile ++ chromiumCaches "${profile}/Partitions/*";
  secretPrefix = "restic${lib.strings.toSentenceCase host}";
  pingHealthcheck = pkgs.writeShellScript "${host}-backup-healthcheck" ''
    uuid=$(${pkgs.coreutils}/bin/cat ${config.age.secrets."${secretPrefix}HealthcheckUuid".path})
    exec ${pkgs.curl}/bin/curl -fsS -m 10 --retry 5 "https://hc-ping.com/$uuid"
  '';
in {
  age.secrets = {
    "${secretPrefix}Transport".file = "${inputs.self}/secrets/${secretPrefix}Transport.age";
    "${secretPrefix}Password".file = "${inputs.self}/secrets/${secretPrefix}Password.age";
    "${secretPrefix}HealthcheckUuid".file = "${inputs.self}/secrets/${secretPrefix}HealthcheckUuid.age";
  };

  services.restic.backups.${host} = {
    repository = "rest:http://${boba.tailscaleIP}:8000/${host}";
    environmentFile = config.age.secrets."${secretPrefix}Transport".path;
    passwordFile = config.age.secrets."${secretPrefix}Password".path;
    # The module's initializer mistakes an active prune lock for a missing
    # repository. Probe read-only without a lock, bound backend retries when
    # boba is unreachable, and initialize only for restic's missing-repo code.
    # 180s: the Persistent catch-up fires ~8s after boot, before the tailnet
    # is usable; a boot on 2026-08-25 needed 96s for the path to boba.
    initialize = false;
    backupPrepareCommand = ''
      #!${pkgs.runtimeShell}
      set +e
      ${pkgs.coreutils}/bin/timeout --signal=TERM --kill-after=5s 180s \
        ${pkgs.restic}/bin/restic --no-lock cat config >/dev/null
      status=$?
      set -e

      case "$status" in
        0)
          ;;
        10)
          ${pkgs.restic}/bin/restic init
          ;;
        *)
          exit "$status"
          ;;
      esac
    '';
    inhibitsSleep = true;

    paths = [
      "/home/lanice"
      "/etc/ssh/ssh_host_ed25519_key"
      "/etc/ssh/ssh_host_ed25519_key.pub"
    ];
    exclude =
      [
        "/home/lanice/Games"
        "/home/lanice/.cache"
        # Stray gvfsd-fuse mount from HM activation's dbus-run-session; root can't lstat it.
        "/home/lanice/.gvfs"
        "/home/lanice/.local/share/Steam"
        "/home/lanice/.steam"
        "/home/lanice/.local/share/lutris"
        "/home/lanice/.local/share/PrismLauncher"
        "/home/lanice/.local/share/Trash"
        "/home/lanice/.config/Claude"
        "/home/lanice/.config/Slack"
        "/home/lanice/.config/discord"
        "/home/lanice/.config/Code/CachedData"
        "/home/lanice/.config/Code/CachedExtensionVSIXs"
        "/home/lanice/.config/Code/User/globalStorage/biomejs.biome/tmp-bin"
        "/home/lanice/.config/Code/User/globalStorage/saoudrizwan.claude-dev/puppeteer/.chromium-browser-snapshots"
        "/home/lanice/.t3/userdata/logs"
        "/home/lanice/.t3/tools"
        "/home/lanice/.config/syncthing/index-v2"
        "/home/lanice/.thunderbird/lanice/ImapMail"
        "/home/lanice/.thunderbird/lanice/global-messages-db.sqlite"
        "/home/lanice/.npm"
        "/home/lanice/.nuget/packages"
        "/home/lanice/.cargo/registry"
        "/home/lanice/.rustup"
        "/home/lanice/.local/share/pnpm/store"
        "/home/lanice/go/pkg"
        "/home/lanice/.local/share/umu"
        "/home/lanice/.local/share/whisper-models"
        "/home/lanice/.bun/install/cache"
        "node_modules"
        ".venv"
        "venv"
        ".next"
        "dist"
        "target"
        ".direnv"
        "__pycache__"
        ".turbo"
        ".mypy_cache"
        ".pytest_cache"
        ".ruff_cache"
      ]
      ++ lib.concatMap electronCaches ["Code" "Cypress" "feishin" "t3code" "t3code-v2"]
      ++ disposableDatabases
      ++ import ./agent-excludes.nix "/home/lanice"
      ++ lib.optionals (host == "longjing") [
        "/home/lanice/dev/skills/workspaces"
        "/home/lanice/Sync/photo-share"
        "/home/lanice/Sync/projects/Love is...the documentary"
        "/home/lanice/Sync/projects/Other Photos"
        "/home/lanice/Sync/projects/Where the past gathers"
        "/home/lanice/Sync/books"
        "/home/lanice/Sync/sd*"
        "/home/lanice/Sync/stable-diffusion"
      ]
      ++ lib.optionals (host == "sencha") [
        "/home/lanice/Sync"
        "/home/lanice/dbos"
        "/home/lanice/dev/projects/theorangeexplorer"
      ];
    extraBackupArgs = [
      "--exclude-caches"
      "--exclude-if-present=.nobackup"
      "--retry-lock=30m"
    ];
    timerConfig = {
      OnCalendar = "hourly";
      Persistent = true;
    };
  };

  systemd.services."restic-backups-${host}" = {
    unitConfig.ConditionACPower = true;
    serviceConfig.ExecStartPost = pingHealthcheck;
  };
}
