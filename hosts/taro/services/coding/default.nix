{
  config,
  pkgs,
  ...
}: let
  fleet = import ../../../fleet.nix;
  account = config.users.users.coding;
  slice = "user-${toString account.uid}";
in {
  imports = [./t3code.nix ./limit-alert.nix ./rex.nix];

  users.groups.coding.gid = 988;
  users.users.coding = {
    isNormalUser = true;
    uid = 1001;
    group = "coding";
    home = "/home/coding";
    createHome = true;
    homeMode = "0700";
    shell = pkgs.bashInteractive;
    hashedPassword = "!";
    # hc's core runs as a user service; without this it ends with the last login.
    linger = true;
    openssh.authorizedKeys.keys = [
      fleet.users.lanice-sencha
      fleet.users.lanice-longjing
    ];
  };

  services.openssh.extraConfig = ''
    Match User coding
      AuthenticationMethods publickey
      PasswordAuthentication no
      KbdInteractiveAuthentication no
      AllowAgentForwarding no
    Match all
  '';

  home-manager.users.coding = import ./home.nix;
  fleet.workspaceSecrets.account = "coding";

  systemd.tmpfiles.rules = map (path: "d ${account.home}${path} 0700 coding coding -") [
    ""
    "/.config"
    "/.ssh"
    "/workspaces"
  ];

  # Shared budget for T3, hc and SSH sessions.
  systemd.slices.${slice}.sliceConfig = {
    MemoryHigh = "9G";
    MemoryMax = "10G";
    TasksMax = 4096;
    CPUWeight = 50;
    IOWeight = 50;
  };

  # Daemon builds escape the account's cgroup.
  systemd.services.nix-daemon.serviceConfig = {
    MemoryHigh = "2G";
    MemoryMax = "3G";
    CPUWeight = 25;
    IOWeight = 25;
  };

  # Keep daemon builds within the remaining host budget.
  nix.settings = {
    max-jobs = 1;
    cores = 2;
  };
}
