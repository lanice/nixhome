# lanice's Linux-only home config; imported for every NixOS host in hosts/common/global/lanice.nix
{
  agents.context = ''
    This is a NixOS system.
  '';

  # Nicely reload system units when changing configs
  systemd.user.startServices = "sd-switch";
}
