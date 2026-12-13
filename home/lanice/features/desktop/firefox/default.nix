{
  pkgs,
  lib,
  config,
  inputs,
  ...
}: let
  isDefault = config.browser.default == "firefox";
in {
  programs.firefox = {
    enable = true;
    # HM 26.05 flipped the default to ~/.config/mozilla/firefox even on legacy
    # stateVersion (warning is gated, value is not). Pin to legacy to keep
    # ~/.mozilla/firefox profile data working until we migrate to XDG.
    configPath = ".mozilla/firefox";
    profiles.lanice = {
      bookmarks = import ./bookmarks.nix {};
      extensions.packages = with inputs.firefox-addons.packages.${pkgs.stdenv.hostPlatform.system}; [
        # https://gitlab.com/rycee/nur-expressions/blob/master/pkgs/firefox-addons/generated-firefox-addons.nix
        ublock-origin
        bitwarden
        addy_io
        skip-redirect
        kagi-search
        toolkit-for-ynab
        multi-account-containers
        link-cleaner

        # bypass-paywalls-clean
        stylus
      ];
      settings = {
        # "widget.gtk.libadwaita-colors.enabled" = false;
        "beacon.enabled" = false;
        "browser.contentblocking.category" = "strict";
        "browser.disableResetPrompt" = true;
        "browser.download.panel.shown" = true;
        "browser.download.autohideButton" = false;
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
        "browser.shell.checkDefaultBrowser" = false;
        "browser.shell.defaultBrowserCheckCount" = 1;
        "browser.startup.homepage" = "https://kagi.com/";
        "browser.startup.page" = 3; # Resume last session.
        "browser.newtabpage.enabled" = false; # Blank new tab page.
        "browser.ctrlTab.sortByRecentlyUsed" = true;
        "browser.toolbars.bookmarks.visibility" = "never";
        "browser.translations.automaticallyPopup" = false;

        "dom.security.https_only_mode" = true;
        "privacy.trackingprotection.enabled" = true;
        "signon.rememberSignons" = false;
        # "identity.fxaccounts.enabled" = false;
        # "permissions.default.shortcuts" = 2;

        # "browser.uiCustomization.state" = ''{"placements":{"widget-overflow-fixed-list":[],"nav-bar":["back-button","forward-button","stop-reload-button","home-button","urlbar-container","downloads-button","library-button","ublock0_raymondhill_net-browser-action","_testpilot-containers-browser-action"],"toolbar-menubar":["menubar-items"],"TabsToolbar":["tabbrowser-tabs","new-tab-button","alltabs-button"],"PersonalToolbar":["import-button","personal-bookmarks"]},"seen":["save-to-pocket-button","developer-button","ublock0_raymondhill_net-browser-action","_testpilot-containers-browser-action"],"dirtyAreaCache":["nav-bar","PersonalToolbar","toolbar-menubar","TabsToolbar","widget-overflow-fixed-list"],"currentVersion":18,"newElementCount":4}'';

        # Fully disable Pocket. See
        # https://www.reddit.com/r/linux/comments/zabm2a.
        "extensions.pocket.enabled" = false;
        "extensions.pocket.api" = "0.0.0.0";
        "extensions.pocket.loggedOutVariant" = "";
        "extensions.pocket.oAuthConsumerKey" = "";
        "extensions.pocket.onSaveRecs" = false;
        "extensions.pocket.onSaveRecs.locales" = "";
        "extensions.pocket.showHome" = false;
        "extensions.pocket.site" = "0.0.0.0";
        "browser.newtabpage.activity-stream.pocketCta" = "";
        "browser.newtabpage.activity-stream.section.highlights.includePocket" =
          false;
        "services.sync.prefs.sync.browser.newtabpage.activity-stream.section.highlights.includePocket" =
          false;
      };
    };
  };

  home.sessionVariables.BROWSER = lib.mkIf isDefault "firefox";
  xdg.mimeApps.defaultApplications = lib.mkIf isDefault {
    "text/html" = ["firefox.desktop"];
    "text/xml" = ["firefox.desktop"];
    "x-scheme-handler/http" = ["firefox.desktop"];
    "x-scheme-handler/https" = ["firefox.desktop"];
  };
}
