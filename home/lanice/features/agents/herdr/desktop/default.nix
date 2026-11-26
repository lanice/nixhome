# Herdr desktop app (~/.config/herdr-app). Only our deltas live here; shipped
# layouts, mods, icons and docs stay Herdr's (it rewrites them every start).
{
  config,
  lib,
  pkgs,
  ...
}: let
  herdr = pkgs.herdr-desktop;
  dir = "${config.xdg.configHome}/herdr-app";

  # Herdr has no key layering (any edit freezes the whole file), so keys.json
  # is rebuilt from the shipped default plus these: new upstream keys still arrive.
  # `upstream`: the default being replaced (null: must be unbound upstream).
  # Tripwire: the build fails once upstream moves either.
  keyOverrides = {
    global."ctrl-shift-n" = {
      upstream = "space.new";
      action = {
        command = "space.new";
        args.folder = config.home.homeDirectory;
      };
    };
    # alt-k to the program (helix etc.), not pane.go:up
    terminal."alt-k" = {
      upstream = null;
      action = "terminal";
    };
  };

  keys =
    pkgs.runCommand "herdr-app-keys.json" {
      nativeBuildInputs = [pkgs.jq];
      overrides = builtins.toJSON keyOverrides;
    } ''
      jq --argjson o "$overrides" '
        . as $d
        | [$o | to_entries[] | .key as $s | .value | to_entries[]
           | select(($d[$s][.key] // null) != .value.upstream)
           | "\($s).\(.key): upstream \($d[$s][.key] // null | tojson), expected \(.value.upstream | tojson)"]
        | if length > 0 then error("herdr default keys moved, re-check keyOverrides: " + join("; ")) else $d end
        | reduce ($o | to_entries[]) as $s (.;
            reduce ($s.value | to_entries[]) as $k (.; .[$s.key][$k.key] = $k.value.action))
      ' ${herdr.src}/defaults/keys.json > $out
    '';

  # Herdr writes settings.json itself (zoom keys, Settings UI), so it can't be
  # a store symlink: these are merged into it on every switch.
  settings = {
    zoom = 1.2;
    font = config.fontProfiles.monospace.family;
    theme = {
      light = "catppuccin-latte";
      dark = "graphite";
    };
  };
in {
  home.packages = [herdr];

  xdg.configFile =
    {
      "herdr-app/keys.json" = {
        source = keys;
        force = true; # ctrl-alt-shift-escape sets it aside and writes defaults
      };
    }
    // lib.mapAttrs' (name: _:
      lib.nameValuePair "herdr-app/themes/${name}" {
        source = ./themes/${name};
        force = true;
      })
    (builtins.readDir ./themes);

  home.activation.herdrAppSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
    f="${dir}/settings.json"
    tmp=$(mktemp)
    if ${pkgs.jq}/bin/jq --argjson s ${lib.escapeShellArg (builtins.toJSON settings)} '. * $s' \
        <(cat "$f" 2>/dev/null || echo '{}') > "$tmp"; then
      cmp -s "$tmp" "$f" || { run mkdir -p "${dir}"; run cp "$tmp" "$f"; }
    else
      warnEcho "herdr-app: $f is not valid JSON, left alone"
    fi
    rm -f "$tmp"
  '';
}
