{
  config,
  lib,
  options,
  ...
}: let
  cfg = config.services.sillytavern;
  configPath = "/var/lib/SillyTavern/config.yaml";
  replacesConfig =
    lib.any (
      def: (def.sillytavern.${configPath}."L+".argument or null) == "${cfg.package}/lib/node_modules/sillytavern/config.yaml"
    )
    options.systemd.tmpfiles.settings.definitions;
in {
  # LLM chat frontend for roleplay/character cards. State (characters, chats,
  # per-user settings) lives in /var/lib/SillyTavern/data.
  services.sillytavern = {
    enable = true;
    port = 8100;
    # listen stays at its default (false), so SillyTavern binds localhost only
    # and is reachable solely through the nginx vhost at tavern.lanice.dev.
    # Whitelist mode off: it would otherwise reject requests based on the
    # X-Forwarded-For tailnet IP that nginx passes along.
    whitelist = false;
  };

  # L+ replaces mutable config with a dangling link. Defaults live in default/.
  systemd.tmpfiles.settings.sillytavern.${configPath} = lib.mkForce {};
  systemd.services.sillytavern.preStart = assert lib.assertMsg (cfg.package.version == "1.19.1" && replacesConfig)
  "SillyTavern package or tmpfiles rule changed: retest config seeding and migration before dropping the L+ override and preStart"; ''
    if [ -L ${configPath} ]; then
      rm ${configPath}
    fi
  '';

  # Declarative config overrides. SillyTavern resolves every config key from
  # SILLYTAVERN_<KEY> (key uppercased, dots -> underscores) before falling
  # back to config.yaml, so values set here always win over the mutable file.
  systemd.services.sillytavern.environment = {
    SILLYTAVERN_ENABLEUSERACCOUNTS = "true";
  };

  homelab.published.sillytavern = {
    subdomain = "tavern";
    proxyTo = cfg.port;
  };
}
