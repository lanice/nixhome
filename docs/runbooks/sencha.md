# sencha runbook

ThinkPad P1 Gen 5, hybrid Intel Iris Xe + NVIDIA RTX A1000 in
PRIME offload mode, COSMIC desktop.

## GPU "fallen off the bus" (Xid 79) is thermal

Kernel signature: `NVRM: Xid ...: 79, GPU has fallen off the bus` then
`Xid ...: 154, GPU Reset Required`, compositor dies, hard power-off needed.
Audio keeps playing because it runs on the independent Intel SOF chip. The
signature is always recoverable from `journalctl -b -1 -k`. It can hit with no
telemetry precursor.

Driver theories were exhausted. GSP-off (`NVreg_EnableGpuFirmware=0`, still in
`hosts/sencha/default.nix`) was confirmed active and did not hold; it is a
candidate for removal. The stress test showed both fans maxed with the GPU at
85°C @ 23W and the CPU pinned at Tjmax, i.e. the heatsink could not move the
heat. Fan/fin cleaning on 2026-07-04 recovered ~18°C (GPU 66°C loaded, 52°C
idle, fans with headroom).

Do not repaste. Per the Lenovo HMM (section 1160, local copy at
`~/Documents/thinkpad-p1-gen5-hmm.pdf`) the thermal module and system board on
RTX models are one FRU with liquid-metal TIM and a do-not-disassemble label.
If it recurs: compressed air, bottom cover off (PH0 captive screws; disable the
built-in battery in BIOS first), clean fans and fin stacks in place, else
Lenovo service. Containment: cap clocks with `nvidia-smi -lgc` and avoid
stacking heavy CPU load on a hot GPU, which was the crash trigger.

Harness in `hosts/sencha/gpu-stress-monitor.nix`:

- `gpu-stress-monitor-start` / `gpu-stress-monitor-stop` log to
  `/tmp/gpu-stress-monitor/`: `smi-query.log` (5s, watch `pcie.link.gen`),
  `dmon.log` (1s), `kernel.log` (Xid/NVRM), `system.log` (CPU temp + fan RPM).
- `gpu-stress-test` runs vkmark and glmark2 on the dGPU.

Correlate GPU temp with fan RPM and CPU temp around the Xid.

## Thunderbolt dock loses USB after replug (2026-06-09)

Unplugging from the ThinkPad TBT3 dock and replugging brings the monitor back
(DP alt-mode) but not the USB hub. The dock's xHCI controller
(`0000:25:00.0`) wedges on the hot re-tunnel: `HC died` on unplug, MMIO reads
`0xffffffff` on replug. Ruled out: PCIe remove + rescan, secondary bus reset on
the parent bridge, s2idle (no S3 on this machine), dTBT firmware update,
kernel bumps, `services.hardware.bolt`. Only a reboot recovers it. Power-cycling
the dock's AC brick for ~10s is untested and worth trying first next time.

## MX Master 4 scroll speed depends on transport

- Bluetooth needs Solaar `hires-smooth-resolution = true` (else ~15x too slow)
- Bolt receiver needs `false` (else ~15x too fast)

On BT the kernel `hid-logitech-hidpp` driver does the `*120/multiplier` math
itself; on the dongle events go through generic `hid-input`, which cannot
re-sync the resolution multiplier when Solaar flips the mode. libinput has no
`REL_WHEEL` scaling knob. Solaar persists one setting per device, so one
transport is always wrong. Fish abbrs `scroll_bt` / `scroll_dock` in
`home/lanice/features/cli/fish/default.nix` toggle it by hand. Do not chase
hwdb or libinput quirks; they were investigated and do not apply.

## Remote coding on taro

The unprivileged `coding` account owns `/home/coding`, repositories, credentials,
and agent state. T3 runs as a system service, Herdr Core as a user service.
These steps also apply to longjing.
Do not use the desktop SSH launcher, `t3 service install`, `npx`, or T3's runtime
updater for this environment. Pair with the existing HTTPS server instead.
Desktop (`t3code.desktop`) and taro's server (`t3code`) both come from the
`llm-agents` flake input, so they always share one version; it moves with
`nix flake update`. Deploy laptops and taro together after active agent work
finishes. Both override `providerPackages = []` so T3 uses the profile's agent
CLIs. llm-agents patches server previews to use nixpkgs' headless Chromium; the
self-downloaded Chrome for Testing cannot run on NixOS. Do not use `t3 update`
for this Nix-managed installation.

Create a DNS A record for `t3code.lanice.dev` pointing to taro's tailnet address,
`100.103.16.7`. Publishing supplies the nginx proxy and ACME certificate. Clients
must join the tailnet; do not expose port 3773 or add public forwarding.

Both laptops' fleet SSH keys can log in directly:

```sh
ssh coding@taro
```

Run the following commands in that remote Bash session. They need no sudo.
Authenticate Codex using device login, after enabling device code login in
ChatGPT's security settings or workspace permissions:

```sh
codex login --device-auth
codex login status
```

If device login is unavailable, reconnect with
`ssh -L 1455:localhost:1455 coding@taro`, run `codex login`, and open its printed
address in the laptop's browser. Authentication belongs to `/home/coding/.codex`,
not lanice's account. Keep login codes and credentials out of chat and logs.

Create a dedicated SSH key manually on taro before cloning private repositories
or signing commits. For unattended service use, the key must work without a
laptop's forwarded agent. A key without a passphrase gives unattended access but
is readable by every coding process running as `coding`; limit repository
permissions accordingly.

```sh
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -C coding@taro
printf '* %s\n' "$(cat ~/.ssh/id_ed25519.pub)" > ~/.ssh/allowed_signers
chmod 600 ~/.ssh/allowed_signers
```

Register only `~/.ssh/id_ed25519.pub` with the relevant forge for repository
access and SSH commit signing. Keep the private key on taro. Git uses the same
author identity and settings as lanice; commits will fail to sign until the
key is available.

`fj` needs its own application token (Forgejo Settings → Applications). Use a
separate token for taro, limited to the scopes needed: every process running as
`coding` can read it. Paste it on stdin, then press Ctrl-D:

```sh
fj --host https://git.lanice.dev auth add-token
fj --host https://git.lanice.dev whoami
```

It is stored in `~/.local/share/forgejo-cli/keys.json`.

Mint a separate one-time pairing link for each laptop:

```sh
t3 auth pairing create --base-dir /home/coding/.t3 --base-url https://t3code.lanice.dev --label longjing
t3 auth pairing create --base-dir /home/coding/.t3 --base-url https://t3code.lanice.dev --label sencha
```

Paste each generated pairing URL into that laptop's T3 remote-environment
connection flow. Do not paste tokens or URLs into chat, issues, or committed
files. Use `t3 auth --help` to inspect or revoke access later. The nginx endpoint
already supplies HTTPS; do not use `t3 pair --tailscale`, which would configure
an additional Tailscale Serve proxy.

Clone projects under `/home/coding/workspaces`, then add those remote paths in
T3. `nix develop` works as the unprivileged account through the system Nix
daemon. T3's upstream Full access default is intentional: agents can run
commands and read or modify all state and credentials owned by `coding`.
The account has no sudo or administrative groups.

The system service owns agent processes independently of SSH sessions and
desktop connections. From lanice's administrative login, use
`sudo systemctl status t3code` and `sudo journalctl -u t3code` for diagnostics.
Startup logs may contain pairing credentials; redact them before sharing.

References: [T3 remote access at v0.0.38](https://github.com/pingdotgg/t3code/blob/v0.0.38/docs/user/remote-access.md)
and [Codex headless authentication](https://developers.openai.com/codex/auth#login-on-headless-devices).

### Herdr on longjing

Longjing runs `herdr-desktop` and `herdr-core` (`hc`). Sencha, taro's `coding`
account and matcha only need `herdr-core`. Update via nixpkgs, not Herdr's
installer or updater.

Check `hc machine ls` and register missing remotes once from longjing:

```sh
hc machine add coding-taro --name taro
hc machine add sencha
hc machine add matcha
```

`coding-taro` is the SSH alias for `coding@taro`; `taro` alone logs in as
lanice. The first connection starts the remote core over SSH. In the desktop
sidebar click **+** beside the machine, or with the window open run:

```sh
herdr-app do space.new --machine sencha
```

Taro enables lingering for `coding`. On sencha, check `loginctl show-user lanice -p Linger`;
if disabled, keep a desktop session logged in for persistent terminals.
Run concurrent agents in separate Git worktrees.

### Herdr app: Claude resume after reboot

Reconnecting to a live terminal keeps its process. After a reboot, Herdr Core
restores a kept terminal as a shell if the program reports no resume command.

On longjing, sencha and taro's `coding` account, `home/lanice/features/agents/herdr/resume.nix`
adds a Claude `SessionStart` hook. It saves `claude.resume` and `claude.resume.cwd`
on the terminal. The recovery fish shell changes to that directory and runs
`claude --resume <id>`. A normal exit clears both labels.

After first enabling this, start Claude in a fresh Herdr shell. Existing sessions
aren't tracked retroactively. Launch flags aren't restored. Check the labels with
`hc get <t> --json` on the host running Claude. Before removing the hooks,
verify [native resume](https://github.com/herdrdev/herdr-core/issues/15) and
check the cursor separately.

### Rex on longjing and taro

Trial alongside Herdr. Longjing runs a personal server. Taro runs a login server
that maps the tailnet login to `coding`, at
`https://taro.<tailnet>.ts.net:7297`; nginx keeps 443.

Connect with the CLI:

```sh
rex -S https://taro.<tailnet>.ts.net:7297 ls
```

Give the port explicitly: 443 on taro is nginx. Unlike SSH to `coding`, access
needs no key: any device logged in to the tailnet as this user gets a shell.

- The first connection after enabling Serve can time out while tailscaled gets
  a certificate (about 30s). Retry.
- Rex starts the account's login shell. On taro that is Bash, and `.bashrc`
  switches to Fish when `REX_SESSION` is set, as it does for SSH logins.
- `nix flake update` also moves Rex's `snapshot` channel. On taro, sessions
  survive the upgrade and keep the old version until they end. On longjing,
  apply it with `systemctl --user restart rex`, which ends sessions.
- Longjing's server stops at logout, ending its sessions.

### Codex

NixOS provides `/etc/codex/config.toml` whenever any Home Manager
user enables `programs.codex.enable`. Adding or removing the Codex Home Manager
feature is the only toggle; no per-host system import is needed. The system
defaults enable hooks and allow 16 concurrent subagent threads. Codex loads them
automatically; user and trusted project settings can override them.
Update checks, analytics and daemon auto-start are disabled. Herdr keeps panes
alive across disconnects. Start a shared server explicitly with
`codex app-server daemon start` when needed. Project instruction discovery tries
`AGENTS.override.md`, `AGENTS.md`, `CLAUDE.local.md`, then `CLAUDE.md`, loading at
most one file per directory.

Codex owns the writable `~/.codex/config.toml`, including project trust and hook
approvals. On taro this is `/home/coding/.codex/config.toml`. No Nix project list
is needed. Codex 0.154.0 automatically records trust when T3 starts a thread with
an explicit working directory, no existing trust decision, and effective write
permission there. Explicitly untrusted projects remain untrusted. The CLI may
prompt for trust; individual hook approvals remain separate.

When migrating from a Home Manager-owned user config, keep any existing regular
file. After switching, `~/.codex/config.toml` must be absent or a writable regular
file. Move any leftover Nix-store symlink aside before launching Codex.

### Resource limits

`user-1001.slice` gives T3, hc, their children, and coding-account SSH sessions
one shared 9 GiB high / 10 GiB maximum memory budget and 4096 tasks.
`coding-limit-alert.timer` reports aggregate OOM/PID-limit events by mail.

Nix-daemon builds run outside that slice. They have a separate 2 GiB high /
3 GiB maximum budget, one build job, and two requested cores. Large builds may
hit this limit; build those on longjing instead. These limits are not a VM or
credential isolation between coding tools.

```sh
sudo systemctl status t3code user-1001.slice
sudo journalctl -u t3code
```

The account migration preserved UID 1001/GID 988, workspace contents, credentials,
and T3/Codex state. The T3 HTTPS endpoint and existing client pairing remain
unchanged. Recovery policy is in
[backup-recovery.md](backup-recovery.md#restore-taros-remote-coding-environment).
