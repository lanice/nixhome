{
  inputs,
  config,
  lib,
  pkgs,
  ...
}: let
  fleet = import ../fleet.nix;
  zfsMountDependency = {
    after = ["zfs-mount.service"];
    requires = ["zfs-mount.service"];
  };
in {
  imports = [
    # Used for bootstrap with nixos-anywhere
    # (modulesPath + "/installer/scan/not-detected.nix")
    # (modulesPath + "/profiles/qemu-guest.nix")

    inputs.srvos.nixosModules.server

    inputs.srvos.nixosModules.mixins-latest-zfs-kernel

    inputs.disko.nixosModules.disko
    inputs.agenix.nixosModules.default

    ./hardware-configuration.nix

    ./disk-config.nix
    ./backup-secrets.nix

    ../common/global
    ../common/tailscale.nix

    ./netconsole.nix
    ./services
  ];

  boot = {
    loader.systemd-boot.enable = true;
    loader.systemd-boot.configurationLimit = 10;
    loader.timeout = 3;
    loader.efi.canTouchEfiVariables = true;

    zfs.forceImportRoot = false;

    kernelParams = [
      "panic=1"
      "boot.panic_on_fail"
      "nvme_core.default_ps_max_latency_us=0"
    ];

    kernel.sysctl = {
      "kernel.hung_task_panic" = 1;
    };
  };

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "no";
    settings.PasswordAuthentication = false;
  };

  services.zfs.autoSnapshot.monthly = 0;

  security.sudo.wheelNeedsPassword = false;

  networking = {
    hostName = "boba";
    hostId = "4bd65d83"; # head -c 8 /etc/machine-id
    networkmanager.enable = true;
  };

  console.keyMap = "us-acentos";
  time.timeZone = "America/New_York";

  environment = {
    enableAllTerminfo = false;
    shells = with pkgs; [fish];
    systemPackages = map lib.lowPrio [
      pkgs.curl
      pkgs.gitMinimal
      pkgs.mtr

      pkgs.ghostty.terminfo
      pkgs.foot.terminfo
      pkgs.kitty.terminfo
      pkgs.wezterm.terminfo
      pkgs.alacritty.terminfo
    ];
  };

  # For initial install. Change password using passwd after first boot, then remove this.
  # users.mutableUsers = lib.mkForce true;
  # users.users.lanice.initialPassword = "password";

  users.users.lanice = {
    openssh.authorizedKeys.keys = [
      fleet.users.lanice-sencha
      fleet.users.lanice-longjing
      fleet.users.juicessh
    ];
  };

  virtualisation = {
    podman = {
      enable = true;
      # Create a `docker` alias for podman, to use it as a drop-in replacement
      dockerCompat = true;
      # Required for containers under podman-compose to be able to talk to each other.
      defaultNetwork.settings.dns_enabled = true;
      # Weekly; drops images left untagged by --pull=newer. No --all: keeps the
      # forgejo runner's act image, which no container holds between jobs.
      autoPrune.enable = true;
    };
    oci-containers.backend = "podman";
  };

  # Rootful Podman state is a separate ZFS dataset. zfs-mount.service creates
  # no generated .mount unit, so every possible storage user must order
  # directly after it; otherwise an early unit can write into the empty stub.
  systemd.services =
    lib.mapAttrs'
    (name: _: lib.nameValuePair "podman-${name}" zfsMountDependency)
    config.virtualisation.oci-containers.containers
    // {
      podman = zfsMountDependency;
      podman-prune = zfsMountDependency;
      forgejo-runner-boba = zfsMountDependency;
    };
  systemd.sockets.podman = zfsMountDependency;

  # Allow containers to reach specific host-native services via the podman
  # bridge. Add ports here as new container ↔ host integrations are wired up.
  # Ports come from the publishing registry so they cannot drift from the vhosts.
  networking.firewall.interfaces."podman0".allowedTCPPorts = with config.homelab.published; [
    prowlarr.proxyTo # for lidarr container
    sabnzbd.proxyTo # for lidarr container
    slskd.proxyTo # for lidarr container
    4416 # bgutil-provider — for lidarr container (yt-dlp POT tokens); not published
    jellyfin.proxyTo # for maintainerr container
    sonarr.proxyTo # for maintainerr container
    radarr.proxyTo # for maintainerr container
    seerr.proxyTo # for maintainerr container
  ];

  # For Jellyfin transcode hardware acceleration
  nixpkgs.config.packageOverrides = pkgs: {
    vaapiIntel = pkgs.vaapiIntel.override {enableHybridCodec = true;};
  };
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver
      intel-vaapi-driver
      libva-vdpau-driver
      intel-compute-runtime # OpenCL filter support (hardware tonemapping and subtitle burn-in)
      vpl-gpu-rt # QSV on 11th gen or newer
    ];
  };

  services.tailscale.useRoutingFeatures = "server";

  # Deauthorize unused Realtek RTL8188 USB WiFi dongle (wlp0s20f0u9).
  # NM was scanning it every ~7m, spamming networkd link UP/DOWN logs.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="0bda", ATTR{idProduct}=="8179", ATTR{authorized}="0"
  '';

  # atlantic (Aquantia AQC107) NIC workaround.
  # The driver emits incorrect UDP checksums with TX checksum offload on,
  # corrupting WireGuard/Tailscale packets — receivers drop ~2.5% as checksum
  # errors (visible as climbing UdpInErrors on the peer), which collapses
  # tunneled throughput to ~2 Mbit/s while raw LAN traffic is unaffected.
  # Surfaced 2026-06-07 when a power outage forced the first reboot since the
  # linux 7.0.9 → 7.0.10 bump. Disabling TX checksum offload makes the kernel
  # compute correct checksums in software (negligible CPU at this 1 Gbit link);
  # RX offload is left enabled. A .link unit is honored by udev regardless of
  # whether systemd-networkd or NetworkManager manages the interface.
  # Re-test removing it after future kernel bumps fix the driver upstream.
  systemd.network.links."10-enp95s0-no-tx-csum-offload" = {
    matchConfig.OriginalName = "enp95s0";
    linkConfig.TransmitChecksumOffload = false;
  };

  system.stateVersion = "25.05";
}
