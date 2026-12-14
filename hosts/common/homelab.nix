{
  lib,
  pkgs,
  ...
}: {
  boot = {
    loader.systemd-boot.configurationLimit = 10;
    loader.timeout = 3;

    # Headless: reboot rather than wait at a failure prompt.
    kernelParams = ["panic=1" "boot.panic_on_fail"];
    kernel.sysctl."kernel.hung_task_panic" = 1;
  };

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "no";
    settings.PasswordAuthentication = false;
  };

  # Colmena deploys as lanice.
  security.sudo.wheelNeedsPassword = false;

  networking.networkmanager.enable = true;
  console.keyMap = "us-acentos";
  time.timeZone = "America/New_York";

  environment = {
    enableAllTerminfo = false;
    shells = [pkgs.fish];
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
}
