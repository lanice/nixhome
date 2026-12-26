{
  inputs,
  config,
  lib,
  options,
  ...
}: let
  domain = config.homelab.published.peertube.fqdn;
  bulkDir = "/data/storage/peertube";
in {
  age.secrets.peertube-secrets = {
    file = "${inputs.self}/secrets/peertube-secrets.age";
    owner = "peertube";
    group = "peertube";
    mode = "400";
  };

  age.secrets.peertube-db-password = {
    file = "${inputs.self}/secrets/peertube-db-password.age";
    owner = "peertube";
    group = "peertube";
    mode = "400";
  };

  systemd.tmpfiles.rules = [
    "d ${bulkDir} 0750 peertube peertube - -"
    "d ${bulkDir}/web-videos 0750 peertube peertube - -"
    "d ${bulkDir}/streaming-playlists 0750 peertube peertube - -"
    "d ${bulkDir}/original-video-files 0750 peertube peertube - -"
    "d ${bulkDir}/redundancy 0750 peertube peertube - -"
  ];

  # The sandbox binds bulkDir at startup.
  systemd.services.peertube = {
    after = ["zfs-mount.service"];
    requires = ["zfs-mount.service"];
  };

  services.peertube = {
    enable = true;
    localDomain = domain;
    enableWebHttps = true;
    listenWeb = 443;
    listenHttp = 9000;

    secrets.secretsFile = config.age.secrets.peertube-secrets.path;

    database = {
      createLocally = true;
      passwordFile = config.age.secrets.peertube-db-password.path;
    };

    redis.createLocally = true;

    dataDirs = [bulkDir];

    settings.storage = {
      web_videos = "${bulkDir}/web-videos/";
      streaming_playlists = "${bulkDir}/streaming-playlists/";
      original_video_files = "${bulkDir}/original-video-files/";
      redundancy = "${bulkDir}/redundancy/";
    };

    configureNginx = true;
  };

  # configureNginx above generates ~20 location blocks (resumable uploads, HLS
  # streaming paths, client assets), so publishing contributes only reachability
  # and the certificate. Flip reachable to "public" here to federate.
  homelab.published.peertube.proxyTo = null;

  # The generated CORS blocks use add_header inside if, which gixy rejects.
  services.nginx.checkConfig.skips = assert lib.assertMsg (lib.hasInfix "if ($request_method" (builtins.readFile "${inputs.nixpkgs}/nixos/modules/services/web-apps/peertube.nix"))
  "the peertube module dropped its if blocks: drop the gixy skip in hosts/boba/services/peertube.nix";
    options.services.nginx.checkConfig.skips.default ++ ["if_is_evil"];
}
