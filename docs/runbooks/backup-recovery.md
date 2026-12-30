# Backup recovery runbook

## Deploy Longjing backups

Boba was deployed and Longjing switched on 2026-09-10. The operator completed
the initial Longjing backup and restored both Boba timers. The landing repo
measured 49 GiB; the shared landing tree measured 259 GiB, leaving about 61 GiB
under the then-configured 320 GiB limit.

Production verification completed on 2026-09-11; all times below are EDT:

- The nightly offsite chain completed at 06:56:24 with `Result=success` and
  exit status 0. Longjing's first copy started at 05:31:57; its copy and both
  prunes completed at 06:55:06. All five repositories completed, and the
  aggregate Healthchecks success ping was accepted.
- The monthly verification was run manually from 15:20:24 to 15:26:14.
  All five repositories passed landing metadata checks, the month's one-twelfth
  offsite data check, and independent landing/B2 restore-and-hash comparisons.
  The service exited successfully and its Healthchecks success ping was accepted.
- Longjing's B2 snapshot `f72b4670` matched original landing snapshot `9702b3a5`,
  captured at 02:00:01. The two restored files had matching SHA-256 digests.
  No credential contents were displayed.
- The landing tree measured about 260 GiB, including 49 GiB for Longjing,
  leaving roughly 60 GiB under the then-configured shared 320 GiB limit.

This verifies sampled repository data and one restored file per repository,
not a full workstation or application restore. The initial deployment checks
are complete; normal hourly, nightly and monthly schedules continue.

### Prerequisites

These are one-time provisioning steps, not part of a routine filter change.
For ongoing checks see [monthly verification](#verify-a-monthly-run) and
[session exclusions](#session-directory-exclusions).

Run from this checkout on Longjing, in a private interactive terminal:

```sh
bash .scratch/longjing-backup/setup.sh
```

This one-off, gitignored wizard performs only the manual setup:

1. Create Longjing's source check in Healthchecks: Simple schedule, period
   one day, grace six hours. Enable the same notifications as Sencha's check
   and keep resume-on-ping. Paste its UUID, not its full ping URL. The wizard
   encrypts it as `secrets/resticLongjingHealthcheckUuid.age` for the declared
   recipients and stages the file for flake evaluation. It sends no ping.
2. Change Sencha's existing source check to period six days, grace one day.
   This is a total deadline of 168 hours, not seven days plus extra grace.
3. Save Longjing's transport password, landing password, offsite password and
   check UUID in Bitwarden. The three repository/transport secrets are already
   generated and encrypted. The wizard decrypts them only in your terminal.

For a different checkout without the wizard, use the same manual settings and
the normal agenix workflow to create `resticLongjingHealthcheckUuid.age` from
the real check UUID. Keep the existing generated passwords; do not regenerate
them after repository initialization.

Complete these steps before switching: the configuration references the UUID
file, so a build alone does not prove that agenix can install the secret.
Review the encrypted changes and keep them in Git. New source files and the
three generated credential files were staged during implementation; the wizard
stages the remaining encrypted UUID. Keep `.scratch/` out of Git.

### Build and switch

While on AC, build both affected deployments:

```sh
nh os build
colmena build --on boba
```

Coordinate the cutover so the nightly chain does not encounter an empty
Longjing repository. Temporarily mask the two Boba timers, and wait for any
already-running offsite or monthly job to finish before switching:

```sh
ssh boba "sudo systemctl mask --runtime --now restic-offsite.timer restic-offsite-monthly.timer"
ssh boba "systemctl is-active restic-offsite.service restic-offsite-monthly.service"
colmena apply --on boba
nh os switch
sudo systemctl start restic-backups-longjing.service
systemctl show restic-backups-longjing.service -p Result -p ExecMainStatus
journalctl -u restic-backups-longjing.service -n 80 --no-pager
```

The status command reports `inactive` and exits nonzero when neither Boba job
is running; that is the desired pre-switch state. Run the commands individually.
The initial Longjing backup must succeed and update its source check. Reconnecting
AC alone does not trigger a run; starting the service explicitly avoids waiting
for the next hourly timer.

Once the landing contains its first snapshot, restore both Boba timers:

```sh
ssh boba "sudo systemctl unmask --runtime restic-offsite.timer restic-offsite-monthly.timer"
ssh boba "sudo systemctl start restic-offsite.timer restic-offsite-monthly.timer"
ssh boba "systemctl list-timers restic-offsite.timer restic-offsite-monthly.timer"
```

If provisioning fails, do not leave the timers masked indefinitely. Finish the
initial landing capture promptly, or roll Boba back to its previous generation
before restoring the timers. An empty configured repo intentionally fails the
offsite chain; do not weaken that check.

Sencha needs no immediate switch: its installed source behavior is unchanged.
The seven-day deadline is an external Healthchecks change. A future Sencha
rebuild uses the shared workstation module with the same capture policy.

### Verify offsite recovery

Let the next 05:30 chain complete. To run it manually, use the command below
only while the server sets have snapshots within their 12-hour freshness window:

```sh
ssh boba "sudo systemctl start restic-offsite.service"
ssh boba "systemctl show restic-offsite.service -p Result -p ExecMainStatus"
ssh boba "sudo journalctl -u restic-offsite.service -n 100 --no-pager"
ssh boba "sudo du --apparent-size -h -d1 /data/backups/restic"
```

Check that Longjing was copied and both tiers pruned successfully, the aggregate
check received its success ping, and the landing tree has headroom below the
shared 1 TiB limit. Stale server snapshots still fail a daytime manual run;
keep their freshness gates rather than treating that as laptop downtime.

### Verify a monthly run

The persistent timer fires on the first at 06:00 local time. For a manual
verification, wait for a successful offsite copy and check that neither job is
running. Avoid the nightly chain. The service reads a monthly subset of B2
and reports the real result to its own Healthchecks check. Run the commands
individually; omit `start` when inspecting a scheduled run. Keep logs private.

```sh
ssh boba "systemctl is-active restic-offsite.service restic-offsite-monthly.service"
ssh boba "sudo systemctl start restic-offsite-monthly.service"
ssh boba "systemctl show restic-offsite-monthly.service -p ActiveState -p Result -p ExecMainStatus -p ExecMainExitTimestamp"
ssh boba "sudo journalctl -u restic-offsite-monthly.service --invocation=0 -o cat --no-pager"
ssh boba "sudo test ! -e /run/restic-offsite-monthly"
```

Require a completed invocation (`inactive`, `success`, exit 0), five passing
repo summaries, ten single-file restores, the aggregate completion message and
no leftover runtime directory. Check the monthly success ping, not the nightly
one. A failure in one repo does not skip later repos. Never ping manually.

For a failed sample, check the following before retrying:

1. The offsite `check --read-data-subset=M/12` uses the month number, and
   the landing check reads metadata. Neither selects the file.
2. The newest B2 snapshot must name a full landing ID in `original`. Look up
   that ID, not the latest landing snapshot. Do not substitute a different
   snapshot or prune to clear an error.
3. The logged ordinal is one-based. For the same B2 ID and month the choice
   repeats: sort regular files smaller than 16 MiB by path, hash the repo
   name, B2 snapshot ID and `YYYY-MM` (each followed by a newline) with
   SHA-256, then reduce the first 15 hex digits modulo the candidate count
   for a zero-based index. An empty list fails.
4. Check both restores, both checksum exits and the digest comparison.
   Restic preserves read-only ancestors. The unit grants its own user access
   to the private scratch copies for reading and cleanup, never to source or
   repository files. Systemd removing the runtime directory after failure
   does not prove the in-script cleanup succeeded.

On 2026-12-13 the first run failed removing a restored subtree under a
read-only ancestor. After the scratch permission fix, the 19:06–19:13 EST
retry passed the same five samples, including cleanup and the aggregate ping.
This verifies sampled bytes, not every pack, application startup or a full
recovery from independent credentials.

### Session directory exclusions

[Shared exclusions](../../hosts/common/agent-excludes.nix) apply to
`/home/lanice` on both workstations, `/home/coding` on taro and `/home/*` on
boba. They omit these entire trees, including transcripts and attachments:

- `.codex/sessions`
- `.claude/projects`
- `.omp/agent/sessions`
- `.pi/agent/sessions`

All backed-up homes also omit `.codex/generated_images`, `.codex/cache` and
selected OMP browser caches. Longjing excludes `~/dev/skills/workspaces`;
Sencha excludes `~/dbos`, `~/dev/projects/theorangeexplorer` and all of
`~/Sync`. Restore eligible `Sync` files from Longjing, not Sencha. Files
that never synced to Longjing are not covered by that copy.
Previous captures age out under normal retention.
Only the workstations honor `.nobackup` and valid `CACHEDIR.TAG` files: restic
keeps the marker and skips the other contents of its directory.

Check [the shared database filters](../../hosts/common/disposable-agent-databases.nix)
for T3, Codex and OMP databases and sidecars. Only workstations opt into the
OpenCode exclusion. Expect to recreate T3 project and thread state. Do not
assume all coding transcripts are lost just because the databases are absent.

After a filter change, wait for a successful capture (on AC for laptops).
Inspect the **new** landing snapshot's listing privately, not file contents.
Verify the session trees, generated images and caches are absent but neighboring
settings and credentials remain. Check workstation-specific exclusions, taro's
excluded checkouts and database sidecars separately. If an exclusion is wrong, revert it and
capture again. Do not rewrite older snapshots. Verify offsite progress after
the next scheduled copy.

### December 2026 deployment evidence (before shared session exclusions)

On 2026-12-13 the 19:00 EST laptop captures and source hooks succeeded.
Longjing's listing omitted all four trees but retained Pi settings and
credentials; Sencha retained Claude, Codex and OMP transcripts. Sencha had no
Pi sessions to check. These landing snapshots postdate that day's B2 copy.

### September 2026 deployment evidence

Before the Pi exclusion, disposable restic snapshots confirmed that Longjing
omitted the original three trees, including small transcripts and non-JSONL
attachments, while retaining neighboring configuration and project files.
The same fixtures confirmed Sencha captured those trees and both hosts
honored `.nobackup`. Those checks used no production data.

The generated offsite and monthly functions were also exercised against separate
disposable local repositories. A stale server source was rejected; the same
stale Longjing snapshot was copied and both tiers pruned. The monthly function
restored matching original/copy snapshots and passed its SHA-256 comparison.

Full NixOS toplevel builds passed again for Longjing and Sencha after this
simplification; Boba's unchanged integration had passed previously. Effective
module evaluation confirmed the three additional exclusions on Longjing and
identical prepare commands and backup flags on both workstations. The setup
wizard passed Bash syntax and ShellCheck checks. The real Healthchecks UUID was
provisioned before deployment; keep its encrypted file available for future builds.

## B2 capacity guardrail

The production bucket's storage cap is `$0.24/day`. Backblaze exposes only
fixed alerts at 75% and 100% of the cap, with no custom storage threshold: the
first fires at `$0.18/day` (about `785 GB`) and the cap represents `1.046 TB`.
The expected steady footprint is about `300 GB`; the remaining `740 GB` covers
one duplicate full upload plus roughly `440 GB` of locked garbage before the
cap stops further growth. Class A, B and C transactions are free, so transaction
caps do not bound this threat.

## Landing quota

Boba's rest-server 0.15.0 is configured with `--max-size 1099511627776` (1 TiB).
This is a shared limit for the entire `/data/backups/restic` path, not a
per-repository limit. In that release, `mux.go` constructs one quota manager
from `server.Path`, and `quota/quota.go` tallies that path recursively,
including every subrepository.

The configured ceiling was raised from 320 GiB to 1 TiB after Longjing's
production verification. It is a runaway-upload safeguard, not an expected
backup size or a B2 spending cap. At the then-observed 260 GiB of landing
data, it left roughly 764 GiB of headroom. Confirm the running flag with:

```sh
ssh boba "systemctl show restic-rest-server.service -p ExecStart"
```

Because the quota is shared, a hostile sender can exhaust the landing
allowance and temporarily deny writes to the other senders; rest-server cannot
provide per-user quotas in one process. `restic-offsite.service` restarts
rest-server in `ExecStopPost` after full or partial runs to recount usage.
Other local deletions also require a recount.

## Landing alerts

`restic-monitor.timer` on boba runs hourly at :20, independent of capture,
copy and prune. It reads landing snapshot summaries without locks or a cache.
It emails `root` (the admin alias) for:

- Logical size down more than 20% or up more than 25% from the previous snapshot.
- File count down more than 25% or `data_added` over 10 GiB before compression.
- Shared landing usage reaching 70%, 85% or 95% of `--max-size`. `du -sbl`
  counts apparent bytes under the whole landing root, not allocated ZFS space
  or B2 usage. Only the highest band is mailed; dropping below it rearms it.

First run checks the newest snapshot against its predecessor. Subsequent runs
check each newer retained snapshot in time order. A planned exclusion can
trigger a one-time drop. Check the snapshot IDs and changed paths before
assuming the drop was intentional. For growth, inspect per-repo sizes and
recent additions before changing retention.

```sh
ssh boba "systemctl list-timers restic-monitor.timer"
ssh boba "sudo journalctl -u restic-monitor.service -n 40 --no-pager"
ssh boba "sudo du -sbl /data/backups/restic"
```

`/var/lib/restic-monitor/state.json` holds the last snapshot baseline per repo
and the quota band. Failed mail delivery leaves state unchanged for retry.
A read failure preserves that check's baseline and triggers the normal unit
failure notifier. After fixing the cause, rerun `restic-monitor.service`.
These checks do not replace source freshness alarms or restore verification.

## Retention grouping

Every `forget` in the offsite chain runs with `--group-by host`. restic applies
the keep policy per group, and its default grouping is `host,paths`; the
`--keep-*` counts are relative to the snapshots in a group, not the calendar.
A group that stops receiving snapshots therefore keeps its last 7 daily /
4 weekly / 12 monthly forever. That happened on 2026-08-23 when ssh host keys
joined the mail-archive set: the nine pre-cutover snapshots
(`/var/lib/mail-archive` only) survived two prunes as a frozen second group.
Grouping by host only lets old path sets compete with new ones for the same
slots and age out normally.

Implications:

- Each repo must keep exactly one writer and one logical set. Two jobs from the
  same host sharing a repo would evict each other's snapshots.
- A sender whose hostname changes (reinstall under a new name) forms a new
  group and freezes the old one the same way. Either keep the name, or forget
  the old group by hand once: `restic forget --host <old> --keep-last 0`.
- Watch the prune output on the 05:30 chain: each repo should print one
  `keep N snapshots:` block per prune. Two blocks means a second group exists
  and something about the sender's identity changed.

## Laptop offsite selection

The nightly chain runs `forget --dry-run --json` on each laptop's landing repo
with the offsite policy (7 daily / 4 weekly / 12 monthly, grouped by host).
Only the `keep` IDs go to `restic copy`. A failed or empty selection skips copy
and both prunes for that repo and fails the aggregate check. Servers still copy
all snapshots. Landing retention still includes 24 hourly laptop snapshots.

On 2026-12-23, before this filter, two hourly laptop snapshots from December 21
cost another four hours of uploads after B2 pruned their data on December 22.
Excluding a folder from future captures does not change older snapshots.

## Offsite upload limit

Measured from boba on 2026-08-23 with `speedtest-cli`: 175.71 Mbit/s
upstream. The offsite chain passes `--limit-upload=10240`, equivalent to
80 Mbit/s (46% of that measurement), leaving roughly half the uplink available
to Jellyfin and game peers. During the first production copy, the B2 object-size
delta was 258,003,084 bytes over 26.55 seconds: 9,489.9 KiB/s (77.74 Mbit/s),
93% of the configured ceiling after request and object-commit overhead.

## Observed offsite performance

The initial four-repository copy on 2026-08-23/24 completed in 5h01m45s,
sent 177.2 GiB, and successfully copied and pruned sencha, Forgejo, mail
archive and boba. The next scheduled 05:30 run copied only new packs and
finished in 1m31s. A scheduled sencha prune under B2 Object Lock produced a
current delete marker over a retained 11,008,430-byte object version; ticket 11
records the exact key, version IDs, hidden timestamp and 2026-09-24 observation
date.

The manual monthly check on 2026-08-24 used rotation group `8/12`, read 14.2
GiB from B2, and finished in 4m26s. It read 556 sencha, 54 Forgejo, 38 mail
archive and 196 boba data packs; metadata checks passed on all four landing
repositories. The four canaries restored the same file from the newest offsite
snapshot and its landing `original`; all SHA-256 comparisons passed and the
monthly healthcheck accepted the success ping.

## Inspect a failed boba capture

Check `restic-backups-boba.service` and its latest invocation privately. The
03:00 job publishes the host PostgreSQL dump at
`/var/lib/postgresql/backup/pg_dumpall.sql` before taking `@backup` snapshots.
Treat the dump, the `system` pool pair (`home`, `var`) and the `data` pool
pair (`storage`, `media`) as distinct recovery points. Do not use the host
dump for container databases. Tracearr's state is crash-consistent.

The privileged hooks use `nsenter` into PID 1's mount namespace. The first
pre-start hook unmounts stale mounts and exits so its cloned namespace is
released. The next cleans up stale snapshots, prepares the dump and snapshots,
and mounts them read-only under `/run/backup`. `BindReadOnlyPaths` exposes
them to restic. Cleanup first retries any pending [Tokenscope restart](#tokenscope-recovery),
then unmounts and destroys temporary snapshots in reverse order. A later
prepare retries stale cleanup. Allow up to 30 minutes for `ExecStopPost`.

```sh
ssh boba "systemctl show restic-backups-boba.service -p ActiveState -p Result -p ExecMainStatus"
ssh boba "sudo journalctl -u restic-backups-boba.service --invocation=0 --no-pager"
ssh boba "findmnt -rn -t zfs -o TARGET | grep '^/run/backup/'"
ssh boba "sudo zfs list -H -o name -t snapshot | grep -Ex '(system/(home|var)|data/(storage|media))@backup'"
```

After completion both filters should have no matches (grep exits 1). Check
for an active job before diagnosing leftovers. Do not unmount live datasets
or destroy snapshots as a test.

## Observed boba backup performance

Measured on boba on 2026-08-23 through the local rest-server:

- Initial snapshot: 184,281 files and 57.693 GiB scanned in 6m43s; 44.535 GiB
  added, 39.694 GiB stored. The service wall time was 6m46s and the landing
  repository occupied 42 GiB.
- Immediate repeat, including stale-snapshot recovery: 184,283 files and
  57.701 GiB scanned in 9s; 3 new, 383 changed, 183,897 unmodified. The fresh
  database dump and other live-state churn added 123.309 MiB logically and
  22.161 MiB stored. Service wall time was 11.957s.
- `/var/cache/restic-backups-boba` occupied 43 MiB after the runs.

These are observations, not alert thresholds. A large departure should be
traced against the configured includes and excludes before changing the set.

## Observed sencha backup performance

Measured on sencha and its boba landing on 2026-08-23:

- The initial broad snapshot processed 1,558,244 files and 179.664 GiB in
  26m09s, adding 125.017 GiB stored. A top-level snapshot inventory traced the
  excess to 23.2 GiB of regenerable pnpm, Go, UMU, Whisper and Bun data; those
  paths were added to the denylist. Steam Link's 2.4 MiB of Flatpak
  paired-device state remains included.
- The corrected warm run processed 723,062 files and 156.482 GiB in 19s,
  adding 23.486 MiB stored. Service wall time was 20.998s.
- During a local boba prune, the next backup logged `repo already locked,
  waiting up to 30m0s`, then saved its snapshot. Service wall time was 25.592s.
- After removing the superseded broad snapshot and pruning with
  `--max-unused=0`, the latest snapshot held 117.993 GiB of compressed raw data
  and the landing occupied 119 GiB. rest-server was restarted afterward so its
  shared in-memory quota counter was re-tallied.

The 20:00 hourly elapse on battery skipped the service, and reconnecting AC did
not start it; the 21:00 elapse remained the fallback. An active backup exposed
a systemd `sleep` inhibitor in `block` mode. The operator declined the
hour-long suspend/wake exercise, so `Persistent=true` is configured but that
wake path was not exercised.

The NixOS restic module's stock initialization probe treats any
`restic cat config` failure as a missing repository. That misclassified an
active prune lock and attempted `restic init`. sencha therefore uses an
equivalent custom initialization probe: lockless read-only config detection,
initialization only for restic's missing-repository exit code, and a 180-second
bound when boba is unreachable. The actual backup retains
`--retry-lock=30m`.

The bound was 30 seconds until 2026-08-25. `Persistent=true` fires the
catch-up about 8 seconds after boot, and `network-online.target` is reached
before the tailnet is usable; on that boot outbound internet took 57 seconds
and the path to boba 96 seconds, so the probe timed out and the unit sat in
`failed` until the next hour. Two earlier boots had the tailnet up within
13 seconds. A probe failure at boot is harmless (the hourly timer retries, no
mail by design) but shows up in `systemctl --failed` on sencha; if that recurs
with 180 seconds, check `journalctl -b -u tailscaled` for `open-conn-track`
timeouts before touching the bound.

The bounded unreachable-boba run failed in 30.051s. The unit had no
`OnFailure`, sent no mail and did not run its success-only healthcheck hook.
The dashboard's last-ping timestamp remained unchanged; its one-day period and
six-hour grace produce the 30-hour deadline.

## Planned workstation downtime

After Longjing's setup, source deadlines are 30 hours for Longjing and 168 hours
for Sencha, including grace. For planned downtime beyond that deadline, pause
only the affected source check in
[Healthchecks](https://healthchecks.io/docs/configuring_checks/).
Under Filtering Rules, keep the default that resumes monitoring on a ping.
After returning, verify a successful hourly backup resumes the check. If none
succeeds, resume it manually so a pause cannot hide a broken backup job.

Do not pause the offsite chain for laptop downtime. It copies and prunes both
laptops' available snapshots regardless of age; empty/unreadable repositories
and copy/prune errors still fail. Server sets retain their 12-hour freshness
gates. A paused source check provides no recovery-point age alarm.

On September 8 and 9, 2026, the old 30-hour offsite gate rejected sencha's
38.5-hour and 62.5-hour snapshots. All three server sets completed their copies
and prunes on both nights, and both days' snapshots were verified in B2.
Sencha's last pre-shutdown snapshot, September 6 at 15:00 EDT, was also in B2,
matched by its landing ID `93a5ee2e` in the offsite snapshot's `original`.

## Forgejo application restore

Snapshots hold one of two layouts. `restic ls <snapshot> /var/lib/forgejo`
shows which.

- **Direct copy** (current): `/var/lib/forgejo` itself, read while
  Forgejo was stopped. **Not yet drilled.**
- **Dump** (older): only `/var/lib/forgejo/dump/*.tar` and
  `.ssh/authorized_keys`. Drilled; see below.

### Direct copy

1. Stop `restic-backups-forgejo.timer` and wait for any running
   `restic-backups-forgejo.service`, which starts Forgejo when it ends. Then stop
   `forgejo.service` and move any existing `/var/lib/forgejo` aside.
2. Restore as root with `restic restore <snapshot> --target / --include
   /var/lib/forgejo --verify`. Keep `data/forgejo.db` together with any restored
   WAL and SHM files. `data/indexers` and `data/repo-archive` are excluded and
   regenerated.
3. Check ownership is `forgejo:forgejo`; numeric IDs can differ on a reinstalled
   host. Run `PRAGMA integrity_check` on the database.
4. Start Forgejo, then the timer. Verify repositories, LFS objects and an SSH
   clone. If SSH fails, run `admin regenerate keys` with the CLI invocation in
   `hosts/taro/services/forgejo.nix` (the CLI is not on PATH).

For a drill, restore to an empty target and follow steps 3 to 5 of the dump
import procedure.

### Dump

Verified on 2026-09-09 with Forgejo 15.0.7, matching taro's deployed build.
Landing snapshot `e3831934` and B2 snapshot `c8528a5a` contain
`/var/lib/forgejo/dump/forgejo-dump-1788942660.tar`. Each tier was restored
independently with `restic restore --include <dump-path> --verify`, using its
own repository password and an empty target directory.

- Landing restore and verification: 12.29 s.
- B2 restore and verification without a restic cache: 46.18 s.
- Archive size: 3,021,482,496 bytes. Both archives and taro's original matched
  SHA-256 `d3bffebcc56403a72b4f9d35bbf7481454ec5cca17a70971b9cc88500b2f0758`.
- Both imported SQLite databases passed `PRAGMA integrity_check`.
- Both isolated instances served `lanice/theorangeexplorer` at commit
  `039a688def0325588e976ab2f4af41fd548536a1` and
  `lanice/obsidian-dnd-laerakond` at
  `590f9204e0e943fcb5f38b542551d9a11aa57031`.
- Authenticated API requests verified both private repositories, commit IDs,
  root file trees and empty issue lists. The operator confirms there are no
  issues to recover. `git fsck --full` passed for every restored repository.
  The restored databases contain no LFS objects.

Import procedure:

1. Extract the selected tar into a private scratch directory. It contains
   `app.ini`, `custom/`, `data/`, `repos/` and `forgejo-db.sql`.
2. Rename `repos/` to `repositories/`. Use `data/forgejo.db` with its restored
   WAL and SHM files, not the SQL export. Forgejo's
   [backup guidance](https://forgejo.org/docs/v15.0/admin/upgrade/#backup)
   confirms the SQLite database is included directly in the dump.
3. Preserve the config and secret files. In the scratch `app.ini`, relocate
   every `/var/lib/forgejo` path to the scratch instance, including file-backed
   secret URIs. Preserve INI key casing; Forgejo ignores lowercase versions of
   uppercase settings. Set `RUN_USER` to the scratch owner and pass explicit
   `--config` and `--work-path` arguments.
4. For a drill, use separate network namespaces with loopback-only HTTP.
   Disable SSH, Actions, cron, mirrors and mail. The verified instances ran as
   `restic`, with `PrivateNetwork=yes`, `ProtectSystem=strict`,
   `ProtectHome=yes`, an empty `/run`, and only the scratch instance writable.
   Production landing repositories, storage and runner state were inaccessible.
5. Verify normal installed-server startup, not the installation page. Generate
   a temporary read-only API token in the scratch database and check repository
   metadata, commits, file trees and issues through that server. Check Git
   object integrity independently. Stop the instances and remove all scratch
   data, including tokens, when finished.

This proves application imports from both backup tiers, not the separate
packet-and-Bitwarden clean-room exercise in issue 09.

After this proof, the legacy rsync ship service/timer, receiver account/key
and `/data/storage/forgejo-dumps` were removed and the cutover deployed to
taro and boba. A fresh production dump triggered restic successfully at
17:30 EDT, creating landing snapshot `bc6393de`. A separate Forgejo-only
copy produced B2 snapshot `4fb4cceb`, matched by `original`, in 5.00 s.
It did not ping the aggregate offsite healthcheck. The nightly 04:31 dump
and 05:30 offsite timers remained active. All drill instances and scratch
data, including temporary tokens, were removed.

## Roundcube PostgreSQL collation repair

Repaired on taro on 2026-10-14 after glibc changed from 2.42 to 2.44.
`roundcube`, `postgres` and `template1` retained version 2.42; Roundcube had
15 locale-dependent indexes. The mail archive itself is outside PostgreSQL.

For another mismatch after an OS upgrade:

1. Pause `phpfpm-roundcube.service`. Take private `pg_dumpall` and custom-format
   dumps, including `template1`; ensure the service resumes even on failure.
2. Connect to each affected database as `postgres`. Run `REINDEX DATABASE
   "<database>"` and `REINDEX SYSTEM "<database>"` as separate, non-transactional
   commands. The former excludes system catalogs. Use bounded lock waits.
3. Refresh mismatched named collations with `ALTER COLLATION ... REFRESH VERSION`,
   then `ALTER DATABASE ... REFRESH COLLATION VERSION`. Never refresh versions
   before rebuilding: metadata refresh alone only hides the warning. Leave
   the non-connectable `template0` pristine.
4. Check heap/B-tree integrity with `pg_amcheck --heapallindexed --parent-check`
   and temporarily installed `amcheck`; remove only extensions added for the
   check. Compare Roundcube table row counts and confirm no invalid indexes or
   remaining version mismatches. Resume PHP-FPM; verify the HTTPS login page
   and `pg_dump` as `roundcube` without warnings.

The repair passed these checks and paused Roundcube for about two seconds.
Root-only safety dumps and the repair log remain on taro at
`/var/lib/postgresql/collation-repair-20261014-152445` (320 KiB). These are local
rollback material, not an off-host backup; normal nightly backups remain active.
No automatic version refresh was added to the Nix configuration.

References: [collation refresh](https://www.postgresql.org/docs/17/sql-altercollation.html),
[reindex scope](https://www.postgresql.org/docs/17/sql-reindex.html).

## Restore taro's remote coding environment

The nightly `forgejo` backup set contains `/home/coding`, excluding `workspaces`,
`.t3/worktrees`, `.herdr/worktrees`, selected caches, and the disposable
T3/Codex/OMP databases and sidecars. Unpushed work in those checkouts is lost.
Herdr configuration and layouts remain included, but the four
[agent session trees](#session-directory-exclusions) do not.

1. Stop `t3code.service`. Disconnect Herdr clients, run `hc server stop` as
   `coding` outside Herdr, then close coding-account shells.
2. Restore `/home/coding`, including retained `.t3`, `.codex`, `.local/state/herdr-core`,
   and `.ssh` files. T3's `state.sqlite` (legacy) and `statev2.sqlite`
   (active) are excluded. `server-owner.sqlite` may be present but holds only
   a process lock; it is not a state backup. Never unlink or replace it while
   a server owns the directory.
3. Set the restored home tree's owner to the current `coding:coding` account,
   keep the home and `.ssh` private, and set private keys to mode `0600`.
4. Clone projects again from their Git remotes into `/home/coding/workspaces`.
   Start `t3code.service` and reconnect Herdr. Pair T3 clients again if needed
   and re-add project paths; its old project or thread database is not restored.
   Herdr layouts cannot recover excluded checkouts or live processes.
   Run `codex login status` as `coding`; reauthenticate if necessary.

Retained files are live-read, not an atomic snapshot. Restore does
not resume in-flight agent processes. If the host was compromised, revoke and replace its
Git key and provider credentials rather than reusing the backed-up credentials.

The September 2026 account migration has a separate root-only rollback copy at
`/var/backups/coding-migration-20260911T040420Z` on taro. Its `home.tar` contains
the complete old home, including workspaces and databases; it is not an off-host
backup. `home.tar.sha256` verifies the archive, and `previous-system` records the
pre-migration system closure. Keep this copy until the migrated environment is
accepted. Do not restore its old absolute paths into the running coding services.

## Bootstrap a workstation's agenix identity

Both workstations use `/etc/ssh/ssh_host_ed25519_key` as their agenix identity.
Sencha's key predates sshd and is now reused by it; Longjing does not run sshd.
The existing Longjing public key already matches the fleet registry.

After reinstalling, prefer restoring the existing key and public key from backup.
Keep the private key root-owned with mode `0600`. If recovery is impossible,
generate a replacement only after confirming the old key is absent. For Longjing:

```sh
sudo install -d -m 0755 /etc/ssh
sudo ssh-keygen -q -t ed25519 -N "" -C root@longjing \
  -f /etc/ssh/ssh_host_ed25519_key
cat /etc/ssh/ssh_host_ed25519_key.pub
```

Use `root@sencha` for Sencha. Update the corresponding `fleet.hosts.<host>.hostKey`,
retain `age.identityPaths`, and re-key every affected secret with a surviving
admin identity before switching. Never rotate a working host identity merely
to add a backup job.

## Observed Podman volume inventory

Inventory taken on boba on 2026-08-23 immediately before moving the rootful
Podman graph root to `system/containers`. Hash-named volumes are runtime-created;
the identifiers below record this migration, not stable configuration names.

| Volume | Owner and purpose | Observed size | Backup decision |
| --- | --- | ---: | --- |
| `pgdata2` | LibreChat `vectordb`; PostgreSQL vector state | 9.3 MiB | Deliberately excluded. LibreChat vector state is disposable. |
| `706a369384c4db0d35c78f8a78938c38abd32b24029fd2b404f178f685d35699` | No current container; empty orphaned anonymous volume | 2 KiB | Deliberately excluded. It contains no state and has no active owner. |
| `91cd6d49bf75f79b9fe073e651a27f0b` | Exited Forgejo Actions job; workflow workspace | 1.3 GiB | Deliberately excluded. Runner workspaces are disposable execution state. |
| `91cd6d49bf75f79b9fe073e651a27f0b-env` | Exited Forgejo Actions job; runner environment volume | 1.1 MiB | Deliberately excluded. Runner environment volumes are disposable execution state. |
| `2342a23ad66172ce12925c6c7c4e815af49f220e6f71362c276ae0e35f6f5449` | Tracearr; image-created `/data/backup` volume | 2 KiB | Deliberately excluded. It was empty; authoritative Tracearr state is in `/var/lib/tracearr` and belongs to the boba backup set. |
| `a4827249f6bdac5f9ca2cc9430ae952b6d460080f88dac860c313e0a1bc514ee` | LibreChat MongoDB; image-created `/data/configdb` volume | 2 KiB | Deliberately excluded. It was empty; MongoDB data is in `/var/lib/librechat/data-node` and belongs to the boba backup set. |

The stateful and runner-owned volumes survived the byte-for-byte migration with
their names unchanged. Recreating MongoDB and Tracearr also recreated their
empty image-declared anonymous volumes, exposing that those two IDs could never
be stable across service restarts. Their declarations now assign the stable
names `librechat-mongodb-configdb` and `tracearr-backup`; the replacement
volumes remain deliberately excluded. LibreChat was removed on 2026-10-03:
`pgdata2`, `librechat-mongodb-configdb` and the `pgdata2` migration dump below
were deleted, and its data ages out of restic under normal retention. The
post-migration inventory is:

- `pgdata2`
- `706a369384c4db0d35c78f8a78938c38abd32b24029fd2b404f178f685d35699`
- `91cd6d49bf75f79b9fe073e651a27f0b`
- `91cd6d49bf75f79b9fe073e651a27f0b-env`
- `librechat-mongodb-configdb`
- `tracearr-backup`

After the reboot, `zfs-mount.service` became active before the Podman socket,
every container and the Forgejo runner. A read-only snapshot mount of
`system/var` showed that the hidden `/var/lib/containers` stub was empty.
Removing the migration copy reduced `system/var` from 230 GiB to 72.1 GiB;
`system/containers` held 159 GiB.

The migration safety dump for the otherwise excluded `pgdata2` volume is
`/data/storage/migration-safety/pgdata2-2026-08-23.sql`. It was created with
`pg_dumpall` before stopping Podman and loaded successfully with `psql
--set ON_ERROR_STOP=1` into a fresh, tmpfs-backed `ankane/pgvector:latest`
container. This dump is a one-off migration artifact, not a recurring backup.

## Tokenscope recovery

Tokenscope uses `/var/lib/tokenscope/usage.sqlite`, owned by `tokenscope` with
directory mode `0700` and database mode `0600`. Usage, collection/session metadata,
retained worktree evidence, project IDs and location assignments all live in
SQLite. There is no external project mapping file.

Boba's backup prepare hook stops an active `tokenscope.service` before the
existing ZFS snapshot operations and restarts it immediately afterward, before
restic uploads. The `system/var` snapshot supplies the entire state directory,
including any rollback journal. Do not copy the live database alone.

`/run/backup/tokenscope-restart-required` records a pending restart. The normal
cleanup hook retries it after a failed preparation or on the next backup.
An inactive service stays inactive. If a restart fails, inspect the service
before removing the marker; it represents an outstanding recovery action.

### Restore procedure

1. Select a successful Boba snapshot containing `/var/lib/tokenscope`.
   For B2, match the offsite snapshot's `original` field to the full landing
   snapshot ID rather than assuming both repositories' `latest` are equivalent.
2. Restore into an empty, private scratch directory, never over running state:

   ```sh
   sudo restic-boba restore "$LANDING_ID" \
     --target /var/tmp/tokenscope-restore \
     --include /var/lib/tokenscope --verify
   ```

   B2 uses repository
   `s3:s3.us-east-005.backblazeb2.com/lanice-restic-offsite/boba`,
   `/run/agenix/resticOffsiteBobaPassword`, and the existing
   `/run/agenix/resticB2Credentials` environment file. Run its restic command
   through a transient systemd unit as `restic`, with that `EnvironmentFile`;
   do not print or place credentials in shell arguments.
3. Use the application revision pinned in `flake.lock`. Run its normal
   `tokenscope serve` command against the restored database and a private
   credential file. Use a separate loopback port and, on Boba, a transient unit
   with `PrivateNetwork=yes`, `ProtectSystem=strict`, `ProtectHome=yes`, and
   only the scratch directory writable. Query it with `nsenter` into its
   network namespace. No collector or original transcript is needed.
4. Compare `/api/usage?from=YYYY-MM-DD&to=YYYY-MM-DD`, `/api/projects`, and
   `/api/collection-states` with the captured reports and project inventory.
   Check session detail and retained provenance, not just totals. Restart the
   isolated instance, then verify project editing preserves IDs, assignments
   and accounting.
5. For actual recovery, stop the production service, restore the whole state
   directory with its transaction files, set ownership to `tokenscope:tokenscope`,
   and start the configured service. Never restore a drill database over
   personal usage. For a drill, stop its unit and remove only its scratch state.

Deployment configuration and encrypted grants follow the existing `nixhome`
and agenix recovery conventions. Keep the repository and `flake.lock` available
on the recovery machine. Boba's backed-up SSH host key can decrypt
`secrets/tokenscopeGrants.age`; the two administrator recipients provide another
recovery path. Restore existing B2/repository credentials from the recovery
vault before opening backups. Collector credentials can be recovered or
rotated independently of SQLite; reporting does not require a source laptop.
Do not put decrypted grants in a derivation, transcript or recovery note.

Schema v6 migrates older databases on startup and requires host-only grants.
For a rollback across this cutover, restore the stopped pre-migration database,
old source-bearing grants and old application together. Switching the binary
alone cannot downgrade a migrated database.

### Deployment and landing restore observed on 2026-09-20

The deployed application was Forgejo revision
`1dcb2480029de11cdf1ba43549e29093248f31f6`, with packaged ccusage `20.0.23`.
The initial production database was empty. A runtime-only service override used
`verification.sqlite` and a synthetic source grant under the same HTTPS proxy,
service account and backup capture. The production database was not populated
with fixtures.

All three packaged readers submitted synthetic usage through trusted HTTPS.
The report contained three records, 460 tokens and `$3.96` API-equivalent cost:
260 uncached input, 120 cache reads, 20 cache creation and 60 output. Five
reasoning tokens were an output breakdown, not additional tokens. Browser
editing created and renamed project `2e85d6905a7427a9d12f6e82e64e69eb` and saved
two assignments, including a checkout mapping used by a retained linked worktree.
Desktop and mobile views showed the shared state. Restart preserved the full
report, provenance, projects, assignments and collected metadata.

Invalid bearer authorization returned 401; unauthorized host identity returned
403. All five JSON project mutation operations and all five HTML mutation actions
rejected cross-site requests with 403 without changing state. HTTPS listened
only on Boba's tailnet address; the application listened on loopback. A connection
through Boba's LAN address failed. Production agenix grants for Longjing, Sencha
and Taro authenticated and rejected other hosts without inserting fixture data.

Landing snapshot
`9556b6119850e4dca971b075502bce58f4885b64047b64079d6ed90b3eb6423c`
captured both databases at 15:47:21 EDT. The backup completed successfully in
14.394 seconds. Journal entries showed Tokenscope stop and restart at 15:47:20,
before restic's upload; the restart marker was absent afterward.

The landing restore passed restic's file verification. An isolated application
on Boba returned exactly the captured report and project inventory after all
synthetic histories and the Git worktree had been deleted. A restart retained
that state, and renaming the restored project preserved its ID and accounting.

Separately, a reconstructed v4 fixture contained three usage rows, three
sessions, three source rows and one worktree association. The pinned package
upgraded it to v5 without changing those rows or the report; project creation
then succeeded. This was isolated upgrade evidence, not a production migration.

The application package and full integration suite passed, as did Boba's
Colmena build and activation, fleet formatting and package checks. Changed Nix
files passed Statix and Deadnix. Global checks reported pre-existing diagnostics
in `hosts/common/fleet-ssh.nix:3`, `hosts/longjing/hardware-configuration.nix:7`
and `home/lanice/features/cli/default.nix:6`; those unrelated files were unchanged.

B2 snapshot
`0e18a9af795eb7b04d7f4845b31678f52d54092c2d4b4315103758c61cedf333`
matched that landing snapshot through `original`. Its restored verification
database matched the landing copy's SHA-256:
`f99a3d2fb309c6ce5b0c2cd2c20a04fc0672c640cf631558756c752039ba4f3f`.
The independently restored B2 application returned the same complete report
and project inventory before and after restart. Project creation, reassignment,
deletion and reassignment back preserved usage, cost and provenance.

The existing offsite chain completed Boba's copy and both prunes. Its aggregate
unit nevertheless failed because the unrelated mail-archive snapshot was
51,500 seconds old, exceeding its 12-hour freshness limit. The failure status,
monitoring and freshness guard were not suppressed. This is successful Tokenscope
offsite recovery, not a claim that the whole fleet's manual offsite run passed.

All drill units, restored directories, local synthetic histories, temporary
credentials and service overrides were removed. The fixture token no longer
authenticates. Production is active with its untouched empty `usage.sqlite`
and the agenix grants; no unattended collectors were installed or enabled.
The populated landing and B2 snapshots remain subject to existing retention.
