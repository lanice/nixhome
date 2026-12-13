{config, ...}: {
  services.paperless = {
    enable = true;
    address = "127.0.0.1";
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
