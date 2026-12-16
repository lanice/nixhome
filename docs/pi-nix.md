# Sharing Pi across machines

[The Pi feature](../home/lanice/features/agents/pi/default.nix) is part of the [Linux agent bundle](../home/lanice/features/agents/default.nix) on longjing and sencha. [Matcha](../home/lanice/matcha.nix) imports it directly. [Taro’s coding user](../hosts/taro/services/coding/home.nix) imports the module but not the feature.

Home Manager merges the package list, UI settings and trust prompt policy into writable `settings.json`. It also merges the word-delete shortcut into `keybindings.json` and disables automatic redemption in `extensions/pi-better-openai.json` before applying the package list. Other bindings, extension preferences, model and thinking level stay local.

## Pre-migration inventory

Longjing, Pi 1.10.0, nixhome `d94df58`. Other machines were checked in the flake, not over SSH.

| Owner | Inventory |
|---|---|
| [Pi feature](../home/lanice/features/agents/pi/default.nix) | Only [longjing](../home/lanice/longjing.nix) enables it. Pinned `llm-agents.pi`, Linux C++ runtime library path for native addons, Node/npm on Pi’s PATH, `AGENTS.md` from host/platform `agents.context`. No declared settings, keybindings or models. |
| [Shared skills](../home/lanice/features/agents/common/default.nix) | `frontend-design` and `screencast`. The [local HM module](../modules/home-manager/pi.nix) links individual files, leaving room for local skills. This repo’s [`.agents/skills`](../.agents/skills) are project resources, not global Pi config. No `.pi/settings.json` here. |
| [Herdr feature](../home/lanice/features/agents/herdr/default.nix) | Links `herdr-pi-agent-state.ts` and `herdr-pi-cursor.ts` when Pi is enabled. The latter restores the bar shape in Herdr. |
| Pi user settings | `~/.pi/agent/settings.json`: `openai-codex/gpt-6.3-astra`, high thinking, hardware cursor on, editor padding 0, output padding 1, terminal progress off, trust `ask`, default tree filter. Also package declarations, device ID and UI/changelog bookkeeping. |
| Local files | `keybindings.json`: backward word deletion adds `ctrl+backspace` to `ctrl+w` and `alt+backspace`. `extensions/native-cursor.ts` removes Pi’s inverse cursor. `extensions/pi-better-openai.json` mixes preferences and persisted state. No `models.json`, `mcp.json`, personal prompt/theme directories or system prompt overrides. |

`pi list` and installed manifests under `~/.pi/agent/npm/node_modules` agree on these three user packages. All sources in `settings.json` are **unversioned**; the versions below are installed snapshots, not shared pins.

| npm package | Version | What comes with it |
|---|---|---|
| [`pi-subagents`](https://github.com/nicobailon/pi-subagents) | 0.90.0 | Extension, `pi-subagents` and `council-mode` skills, six prompts. No custom subagent config found. |
| [`@juicesharp/rpiv-ask-user-question`](https://github.com/juicesharp/rpiv-mono/tree/main/packages/rpiv-ask-user-question) | 2.16.0 | Question dialog. No separate XDG config found. |
| [`@monotykamary/pi-better-openai`](https://github.com/monotykamary/pi-better-openai) | 0.3.15 | Usage/footer, image generation, search, live voice and service tier. Local image default `gpt-image-2.5` differs from this release’s `gpt-image-2.6`. Depends on `sharp` and optional platform binaries. |

**Keep local:** credentials, project trust decisions, `models-store.json` (not `models.json`), device ID, histories, sessions, missions, crash and extension state, and Pi’s npm tree/lockfile. Don’t sync the agent directory or import the entire settings file into the Nix store. See [Pi configuration](https://github.com/earendil-works/pi/blob/v1.10.0/packages/coding-agent/docs/configuration.md).

[pi-better-openai](https://github.com/monotykamary/pi-better-openai#readme) defaults to automatic redemption of expiring banked resets. Its guard is local to each agent directory. The shared config sets `usage.autoRedeemBankedResets = false`; project-local overrides can still take precedence.

[Pi’s changelog](https://github.com/earendil-works/pi/blob/v1.10.0/packages/coding-agent/CHANGELOG.md) says `showHardwareCursor` has suppressed the software cursor since 1.2.0, and `enableInstallTelemetry` was removed in 1.7.0. The former replaces `native-cursor.ts`, not the separate Herdr cursor-shape fix.

## Options

1. **Seed once.** Copy selected defaults only on first setup. All later local edits stick, but existing machines never pick up changes automatically. Good for the initial model or extension preferences.
2. **Merge on activation (chosen).** Use `mutableSettings` for Pi and [Home Manager’s JSON merger](https://github.com/nix-community/home-manager/blob/e2161c597c8ffcb518c28dd47bbd16db28a7cc9c/modules/lib/generators.nix) for keybindings and extension config. The built-in `keybindings` option would make the entire file read-only.
3. **Lock more when necessary.** Pin selected sources, e.g. `npm:pi-subagents@0.90.0`, for matching direct versions. For reproducible transitive dependencies or offline installs, build whole Pi packages with Nix and expose them at stable local paths. Preserve manifests, skills and prompts, not just extension entry points. Remove the equivalent npm declaration to avoid duplicate loading. This costs more, especially with native addons on Linux and macOS. See [Pi package semantics](https://github.com/earendil-works/pi/blob/v1.10.0/packages/coding-agent/docs/packages.md).

### Day-to-day behavior with option 2

- `pi -e npm:…` for one invocation, `pi install -l …` for a trusted project, `pi install …` for this machine. Promote an experiment to Nix when it should follow you. Local changes are not synced back to Git.
- On activation, declared keys win. The [merge filter](https://github.com/nix-community/home-manager/blob/e2161c597c8ffcb518c28dd47bbd16db28a7cc9c/modules/programs/pi-coding-agent-settings-filter.jq) replaces a matching package **as a whole**. A local pin or `pi config` resource filter for that same package will be reset. Unrelated packages survive. To retire one, drop it from Nix and run `pi remove <source>` on each machine. Close Pi before activation.
- Pi installs missing packages at startup or `/reload`, so first use needs registry access. Use [`pi update --extensions`](https://github.com/earendil-works/pi/blob/v1.10.0/packages/coding-agent/docs/cli.md#package-commands) for extensions; update Pi itself through the flake.
- [Tokenscope](../hosts/longjing/default.nix) collects Pi sessions on longjing; [sencha](../hosts/sencha/default.nix) and [matcha](../hosts/matcha/default.nix) don’t include Pi in their tool lists. The [workstation backup](../hosts/common/workstation-backup.nix) excludes Pi sessions specifically on longjing. Enabling Pi alone changes neither policy.

## Existing Nix tooling

**Home Manager already handles writable settings.** At this repo’s [pinned revision](https://github.com/nix-community/home-manager/blob/e2161c597c8ffcb518c28dd47bbd16db28a7cc9c/modules/programs/pi-coding-agent.nix), `programs.pi-coding-agent.mutableSettings = true` merges declared settings into writable `settings.json` at activation. It matches npm/Git packages independently of version/ref, preserving unrelated entries. Removing a declaration does **not** remove its previous value. `extraPackages` adds executables to `PATH`, not Pi extensions. Declaring `settings.packages` still delegates installation to [Pi’s package manager](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/packages.md), unless the entries point to already-built local resources.

**Third-party configuration solutions:**

| Project | What it actually manages |
|---|---|
| [jpe-nix/nix-pi](https://github.com/jpe-nix/nix-pi/blob/efbdf7e8cced7d7ed1263bf512ba00308b5f2c01/modules/pi.nix) | Extends upstream HM with `extensions`, `skills`, `prompts`, `themes` and `system` using ordinary file declarations. No dependency installer or wrapper. |
| [lukasl-dev/pi.nix](https://github.com/lukasl-dev/pi.nix/blob/5eb345787cb604a5390c9170438449a378ec1643/coding-agent/options.nix) | HM/NixOS modules and wrapper passing explicit extension paths. Recursively merges writable settings on launch; declared arrays replace existing arrays rather than matching package identities. |
| [mateusdcc/nixpi](https://github.com/mateusdcc/nixpi/blob/06d4e267c867e0acd3de6d4a93489f533650c26a/modules/core/output.nix) | Composes packaged extensions, providers, skills and runtime dependencies into a wrapper with generated **immutable** settings. |
| [mlavrinenko/piqnix](https://github.com/mlavrinenko/piqnix/blob/d159da650a0429974b94b51bb5fbae58acb2f46e/modules/core/build.nix) | In sealed mode, reconciles writable settings when the generated configuration changes. Removes stale owned top-level keys. Resources use bundles rather than `settings.packages`. |
| [mp-complete/pi-nix-wrapper](https://github.com/mp-complete/pi-nix-wrapper/blob/81605748278fbd636e26353df2f58ebc673dac77/wrapperModules/pi/module.nix) | Wrapper-based resource loading with configurable discovery and a [`mkPiPackage`](https://github.com/mp-complete/pi-nix-wrapper/blob/81605748278fbd636e26353df2f58ebc673dac77/lib/mkPiPackage.nix) helper assembling a Pi manifest and store-backed resources. |
| [vabatta/pi-nix](https://github.com/vabatta/pi-nix/blob/115c03cb5555a0b34f2db78882614f396026627b/modules/pi.nix) | Typed package declarations; mutable mode seeds settings once rather than reconciling them. [Deprecated and archived](https://github.com/vabatta/pi-nix). |

**Packaging only:** [Pi upstream’s flake](https://github.com/earendil-works/pi/blob/d102e74dbb7ceab96c6476b94dd9c96ad962a4a8/flake.nix) exports packages, apps and an overlay. The pinned [nixpkgs `pi-coding-agent`](https://github.com/NixOS/nixpkgs/blob/39b5f66b5e5b20ccd09f8bb68dfb44126068fe94/pkgs/by-name/pi/pi-coding-agent/package.nix) builds from source; [llm-agents.nix `pi`](https://github.com/numtide/llm-agents.nix/blob/3cc0e32f1d3cd6cfc770c7a340f28064d23dd3ad/packages/pi/package.nix) defaults to a Bun executable built from npm. These supply the CLI, not a declarative extension or settings manager.
