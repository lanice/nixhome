{
  config,
  lib,
  pkgs,
  ...
}: {
  services.paperless = {
    enable = true;
    # paperless-ngx 3.4.2 pins torch<2.15; nixpkgs has 2.15.0. Asserts force removal once upstream moves.
    package = let
      p = pkgs.paperless-ngx;
    in
      assert lib.assertMsg (p.version == "3.4.2") "paperless-ngx bumped to ${p.version}: drop torch relax override if build passes without it";
      assert lib.assertMsg (!lib.elem "torch" (p.pythonRelaxDeps or [])) "nixpkgs now relaxes torch for paperless-ngx: drop override";
        p.overrideAttrs (old: {
          pythonRelaxDeps = (old.pythonRelaxDeps or []) ++ ["torch"];
        });
    address = "0.0.0.0";
    port = 58080;

    dataDir = "/home/paperless";
    consumptionDir = "/home/paperless/consume";

    consumptionDirIsPublic = true;

    settings = {
      PAPERLESS_DEBUG = false;
      PAPERLESS_OCR_LANGUAGE = "eng+deu";
      PAPERLESS_CSRF_TRUSTED_ORIGINS = config.homelab.published.paperless.url;
    };
  };

  homelab.published.paperless.proxyTo = config.services.paperless.port;
}
