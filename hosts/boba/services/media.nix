{config, ...}: let
  media = config.homelab.media;
  mediaGroup = media.group;
  mediaMount = {
    after = ["zfs-mount.service"];
    requires = ["zfs-mount.service"];
  };
in {
  services.jellyfin = {
    enable = true;
    group = mediaGroup;
    openFirewall = true;
  };

  services.seerr = {
    enable = true;
    port = 5055;
  };

  services.sonarr = {
    enable = true;
    group = mediaGroup;
    settings.log.level = "info";
  };

  services.radarr = {
    enable = true;
    group = mediaGroup;
    settings.log.level = "info";
  };

  services.bazarr = {
    enable = true;
    group = mediaGroup;
  };

  services.prowlarr = {
    enable = true;
    settings.log.level = "info";
  };

  services.nzbhydra2 = {
    enable = true;
  };

  services.navidrome = {
    enable = true;
    group = mediaGroup;
    settings = {
      MusicFolder = media.shares.music.path;
      # Bind on all interfaces so containers can reach it via the podman bridge.
      # LAN exposure is gated by the firewall (port 4533 only opened on podman0).
      Address = "0.0.0.0";
      # nixpkgs defaults Folder to ${finalPackage}/share/plugins, absent without
      # plugins; navidrome then mkdirs it in the store and dies.
      Plugins.Enabled = false;
    };
  };

  # Native /data/media has no .mount unit. Order binds, watchers and writers
  # on switches too: Navidrome once bound the stub and marked every track missing.
  systemd.services = {
    navidrome = mediaMount;
    jellyfin = mediaMount;
    sonarr = mediaMount;
    radarr = mediaMount;
    bazarr = mediaMount;
  };

  services.audiobookshelf = {
    enable = true;
    group = mediaGroup;
    port = 8588;
  };

  homelab.published = {
    jellyfin = {
      subdomain = "watch";
      # nixpkgs' jellyfin module exposes no port option — 8096 is fixed by the
      # upstream package, so this is the only place it can be written.
      proxyTo = 8096;
    };

    seerr = {
      subdomain = "browse";
      proxyTo = config.services.seerr.port;
    };

    navidrome = {
      subdomain = "music";
      proxyTo = config.services.navidrome.settings.Port;
    };

    audiobookshelf.proxyTo = config.services.audiobookshelf.port;
    sonarr.proxyTo = config.services.sonarr.settings.server.port;
    radarr.proxyTo = config.services.radarr.settings.server.port;
    bazarr.proxyTo = config.services.bazarr.settings.general.port;
    prowlarr.proxyTo = config.services.prowlarr.settings.server.port;
    # As with jellyfin, nixpkgs' nzbhydra2 module exposes no port option.
    nzbhydra.proxyTo = 5076;
  };
}
