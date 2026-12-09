{lib, ...}: {
  nixpkgs.overlays = [
    (final: prev: {
      # Discord 1.0.171 dropped the legacy module updater: point build_info.json at the store modules.
      # Backport of NixOS/nixpkgs#596428; eval fails once nixpkgs ships it.
      discord = prev.discord.override {
        unwrappedDiscord = prev.discord.unwrappedDiscord.overrideAttrs (old:
          assert lib.assertMsg (!lib.hasInfix "localModulesRoot" (old.postInstall or "")) "nixpkgs ships the Discord localModulesRoot fix (#596428): drop hosts/common/discord.nix"; {
            nativeBuildInputs = old.nativeBuildInputs ++ [final.jq];
            postInstall =
              (old.postInstall or "")
              + ''
                for app in $out/opt/*/; do
                  jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
                    "$app/resources/build_info.json" > build_info.json
                  install -m444 build_info.json "$app/resources/build_info.json"
                done
              '';
          });
      };
    })
  ];
}
