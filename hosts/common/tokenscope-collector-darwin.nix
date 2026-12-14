# launchd twin of tokenscope-collector.nix; same options, paths and flags.
# No systemd sandboxing or LoadCredential: the token is owned by the account.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.fleet.tokenscopeCollector;
  common = import ./tokenscope-collector-common.nix {inherit config inputs lib pkgs;};
  token = config.age.secrets.${common.secret}.path;
  logDir = "/var/log/tokenscope";
  stateDirectory = tool: "/var/lib/${common.stateDirectory tool}";
in {
  inherit (common) options;

  config = lib.mkIf (cfg.account != null) {
    inherit (common) assertions;

    age.secrets.${common.secret} =
      common.credential
      // {
        owner = cfg.account;
        group = "staff";
      };

    # launchd creates neither state nor log directories.
    system.activationScripts.extraActivation.text =
      lib.concatMapStrings (tool: ''
        install -d -m 0755 ${lib.escapeShellArg (dirOf (stateDirectory tool))}
        install -d -m 0700 -o ${cfg.account} -g staff ${lib.escapeShellArg (stateDirectory tool)}
      '')
      cfg.tools
      + ''
        install -d -m 0700 -o ${cfg.account} -g staff ${logDir}
      '';

    environment.etc."newsyslog.d/tokenscope.conf".text = ''
      ${logDir}/*.log ${cfg.account}:staff 600 4 1024 * GN
    '';

    launchd.daemons = common.forTools (tool: let
      command = common.command {
        inherit tool token;
        sep = "=";
      };
    in {
      serviceConfig = {
        # activate-agenix decrypts in its own daemon; the run at load races it.
        ProgramArguments = [
          "/bin/sh"
          "-c"
          "/bin/wait4path ${token} && exec ${lib.escapeShellArgs command}"
        ];
        UserName = cfg.account;
        Umask = 63; # 0077
        # Hourly; a slot missed asleep runs once on wake.
        StartCalendarInterval = [{Minute = 0;}];
        # Retry failures (e.g. offline) no sooner than 15 min. Implies a run at load.
        KeepAlive.SuccessfulExit = false;
        ThrottleInterval = 900;
        ProcessType = "Background";
        StandardOutPath = "${logDir}/${tool}.log";
        StandardErrorPath = "${logDir}/${tool}.log";
      };
    });
  };
}
