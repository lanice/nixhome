{
  config,
  pkgs,
  ...
}: {
  services.tailscale = {enable = true;};

  # Run `tailscale up` before relying on SSH.
  services.openssh.openFirewall = false;

  environment.systemPackages = [pkgs.tailscale];

  networking.firewall = {
    enable = true;

    # always allow traffic from your Tailscale network
    trustedInterfaces = ["tailscale0"];

    allowedUDPPorts = [config.services.tailscale.port];
  };
}
