# rebuild changes, file by file

What to edit to reach [the spec](./rebuild.md). The
[runbook](./rebuild-runbook.md) covers the cutover itself.

- `[now]` is safe on the live fleet and shortens the outage.
- `[rebuild]` breaks a running host. Keep it on a `rebuild` branch until that
  host is reinstalled. `just update` and the flake update both deploy `main`.

## silent breakages

None of these fails a build.

**Dropping `trustedInterfaces`.** These are reachable only because
`tailscale0` is trusted. Each needs
`networking.firewall.interfaces.tailscale0.allowedTCPPorts`, which can be added
`[now]` because it changes nothing while the interface is trusted.

| file | port |
| --- | --- |
| `services/caddy.nix`, under `tailnetOnly` (helium) | 443 |
| `services/monitoring/client.nix` | 9100, and 9633 where SMART runs |
| `services/minecraft.nix` exporters | 9150, 9256 |
| `services/monitoring/server.nix` (Loki) | 3100 |
| `services/tangled/knot.nix` | 2222 |
| `services/backups/default.nix` (server half) | 2200 |
| `common/ssh.nix` | 22 on `tailscale0` for workstations, if you want to reach them |

**Removing Tailscale SSH.** `borg-maintain.sh`, `restore-dr.sh`,
`export-tarball.sh` and parts of [backups](./backups.md) reach Helium on 22 and
rely on Tailscale answering there. OpenSSH will answer instead, so they need
your keys in `authorized_keys`. With two-factor auth they also need
`ControlMaster`, or every connection costs a touch.

**Backup paths.** Keep `/var/lib`, `/home` and `/etc` as the backup paths and
read them through the bind mounts. Backing up `/persist/...` instead would stop
the `/var/lib/postgresql` and `<sqlite>*` excludes matching, and live database
files would be archived torn ([why](./backups.md#databases)).

**Persisted state.** A unit's `StateDirectory` is not a complete list. On
2026-12-02 it missed the knot, Paperless, Grafana, Loki, Piper, Minecraft,
Docker, Tailscale and sbctl. See "persist list" below.

**LUKS keyfiles.** `modules/disko/btrfs-luks-raid1.nix` writes the companion
drives' keyfiles to `/etc/luks`, on the root that gets wiped. Move `keyDir` to
`/persist/etc/luks`.

**Shared secrets and the agent guest.** Every host can decrypt
`tailscale/auth.age`, `ntfy/token.age` and the owner password. Split them per
host before the guest joins `homelab.hosts`.

## flake and fleet data

| file | change | when |
| --- | --- | --- |
| `flake.nix` | add `preservation` or `impermanence`, and `microvm` | rebuild |
| `modules/flake/hosts.nix` | import the new modules. Build the guest | rebuild |
| `homelab.nix` | add `agent`. Remove `owner.gpgKey`. New borg `basePath`. Tailnet addresses, if you do not reassign the old ones | rebuild |
| `modules/options.nix` | drop `gpgKey` | rebuild |
| `modules/flake/restore.nix` | local-repository reasons, if repositories change | rebuild |

## keys and secrets

| file | change | when |
| --- | --- | --- |
| `keys/age_<host>.pub` (new) | each host's `age1pq1` recipient | rebuild |
| `keys/root_<host>.pub` | stays the SSH host pin, with new keys | rebuild |
| `keys/mldsa_<host>.pub` (new) | the host's ML-DSA public key | rebuild |
| `keys/age_admin_*.pub`, `age_recovery.pub` (new) | admin and recovery recipients | rebuild |
| `keys/` user keys | `ed25519-sk` login key and one ML-DSA key per workstation replace `yubikey.pub` | rebuild |
| `keys/yubikey_age.pub`, `pgp.asc` | delete | rebuild |
| `keys/knot_argon.pub` | update if the knot's host key changes | rebuild |
| `keys/cloudflare-origin-pull.pem` | [rotate](./rebuild.md#origin-pull-certificate). That Caddy loads two CAs from one file is not verified | now |
| `secrets/secrets.nix` | read the age files, not `root_*.pub`. Admin and recovery in place of `yubikey_age`. Per-host password and ntfy token | rebuild |
| `secrets/**/*.age` | re-create per the [runbook table](./rebuild-runbook.md#secrets) | rebuild |
| `secrets/borg/*/ssh_key.pub` | new ML-DSA keys, plus `agent` | rebuild |

## common modules

| file | change | when |
| --- | --- | --- |
| `common/default.nix` | `age.identityPaths` to the `age1pq1` identity under `/persist`. Import the persistence module | rebuild |
| `common/persist.nix` (new) | the shared persist list and `neededForBoot` | rebuild |
| `common/fleet.nix` | require the recovery recipient instead of the YubiKey. Change the message | rebuild |
| `common/ssh.nix` | pin both host key types. Per-interface openings | rebuild |
| `common/default.nix` or a new `common/sshd.nix` | `services.openssh.hostKeys` without RSA, paths under `/persist`. `AuthenticationMethods publickey,publickey` under `Match LocalPort 22` | rebuild |
| `common/user.nix` | new authorized keys. Per-host password | rebuild |
| `common/swap.nix`, `nix.nix` | check builds fit on a tmpfs root | rebuild |
| `common/btrfs.nix` | check snapper and the exclude list against the new subvolumes | rebuild |
| `services/tailscale.nix` | set `--ssh=false`, remove `trustedInterfaces`, `useRoutingFeatures = "client"` | rebuild |
| `tailscale/policy.hujson` (new) | the ACL table from the spec | now |

NixOS already generates `mldsa44-ed25519` host keys by default, and RSA ones.
Without the new pin, clients keep authenticating hosts with ed25519. Inject
both keys with `nixos-anywhere --extra-files`. Activation decrypts with age
1.3.2, which reads `age1pq1`.

## disks and boot

| file | change | when |
| --- | --- | --- |
| `modules/disko/btrfs-luks-raid1.nix` | `--key-size=512` (covers the root array and both companion drives). `/persist` subvolume, tmpfs `/`. `keyDir` under `/persist`. Enroll a recovery key on the root array | key size now |
| `modules/disko/btrfs-ovh.nix` | `/persist` subvolume and a blank root snapshot | rebuild |
| `modules/nixos/ovh.nix` | initrd unit that rolls `/` back. New IPv6 values if instances are replaced | rebuild |
| `hosts/helium/disko.nix` | LUKS, `/persist`, tmpfs `/` | rebuild |
| `hosts/helium/default.nix` | lanzaboote in place of systemd-boot, TPM unlock. Check the NUC has a usable TPM2 | rebuild |
| `modules/nixos/workstation/lanzaboote.nix` | move up a level so Helium can import it | rebuild |
| `hosts/helium/external-hdd.nix` | keep `fileSystems`. Never move it into disko | |
| `hosts/{argon,carbon}/default.nix` | OVH addresses, if replaced | rebuild |

## workstations and home

| file | change | when |
| --- | --- | --- |
| `workstation/default.nix` | drop the YubiKey age identity. Choose one SSH agent: `services.gnome.gcr-ssh-agent.enable` is on today and `programs.ssh.startAgent` off. Whether gcr passes `sk` and ML-DSA keys is not verified. Persist sbctl, Bluetooth, fwupd, NetworkManager | rebuild |
| `workstation/yubikey.nix` | remove `age-plugin-yubikey` and the `ageBin` wrapper. Keep `pcscd` only for a PIV forge key, which also needs `programs.ssh.agentPKCS11Whitelist` | rebuild |
| `home/programs/yubikey.nix` | delete the age identity file | rebuild |
| `home/programs/ssh.nix` | `ControlMaster` and `ControlPersist` for fleet hosts, forge `IdentityFile` with `IdentitiesOnly` | rebuild |
| `home/programs/git.nix` | SSH signing, as `albedo.nix` does | now, after runbook step 1 |
| `home/programs/gpg.nix`, `home/default.nix` | delete and drop the import | after cutover |
| `home/workstation.nix` | remove `gpg-agent` and the `yk-*` aliases | after cutover |

GPG stays until the new keys work everywhere: its auth subkey is what GitHub,
the knot and rsync.net accept today.

## services

| file | change | when |
| --- | --- | --- |
| `services/backups/default.nix` | new rsync.net path (hardcoded `./borg/`), per-host ntfy token, open 2200 on `tailscale0` | rebuild |
| `services/monitoring/server.nix`, `alerts.nix` | email receiver for critical alerts and a dead-man ping | now |
| `services/monitoring/client.nix` | persist `/var/lib/alloy`, per-host ntfy token if used | rebuild |
| `services/caddy.nix` | open 443 on `tailscale0` under `tailnetOnly` | now |
| each service module | declare what it persists beside its backup dump | rebuild |
| `services/tangled/spindle.nix` | persist `/var/lib/spindle`. Decide on Docker state | rebuild |
| `services/albedo.nix` | move into the guest. Listen on the guest address. Drop the `agent-egress` chain. New authorized keys | rebuild |
| `services/ntfy.nix`, `secrets/ntfy.age` | one token per host | rebuild |
| `hosts/helium/proxy.nix` | proxy Albedo to the guest, keep the 403 rule | rebuild |

## agent VM

| file | change | when |
| --- | --- | --- |
| `hosts/helium/agent-vm.nix` (new) | microvm declaration, tap interface, input dropped except DHCP and DNS, no LAN route. Scope today's global port 22 | rebuild |
| `hosts/agent/default.nix`, `proxy.nix` (new) | the guest: tailscale with `tag:agent`, writable store overlay, backups | rebuild |

The guest imports everything in `common/`. Turn `smartd` off as `ovh.nix`
does, keep it out of `monitoring.physicalDisks`, and check the btrfs and swap
settings make sense inside it.

## scripts, tests, CI

| file | change | when |
| --- | --- | --- |
| `justfile` | `age_identity` default. A recipe or script to install a host | rebuild |
| `scripts/install-host.sh` (new) | generate keys on tmpfs, run `nixos-anywhere --extra-files` | rebuild |
| `scripts/restore-keys.sh`, `restore-dr.sh`, `borg-maintain.sh` | new identity. OpenSSH on 22. New paths | rebuild |
| `scripts/rsync-authorized-keys.sh` and its test | it treats `keys/yubikey.pub` as your bare entry, and `.../borg` is hardcoded | rebuild |
| `scripts/backup-restore-test.sh` | keep `/var/lib/backup-canary` persisted | rebuild |
| `tests/architecture.nix` | `testWrongSecretRecipient` hardcodes the "recovery YubiKey" message | rebuild |
| `tests/restore-recipes.sh` | check its mocks against the new identity handling | rebuild |
| `tests/` (new) | every `.age` file is post-quantum only. Every database exclude still matches its path | rebuild |
| `.tangled/workflows/flake-update.yml` | push a review branch. Take host names from `nixosConfigurations`. Where it runs is [undecided](./rebuild-runbook.md#decide-first) | now |

## docs

Update with the change that makes each one wrong: `README.md` (provisioning,
keys), `CLAUDE.md` and `AGENTS.md` (secrets and YubiKey text), `architecture`,
`secrets`, `keys`, `backups`, `network`, `hosts`, `services`, `monitoring`,
`desktop` and `decisions`.

## persist list

Build it from the hosts, not from the config.

1. `[now]` On each live host, record
   `sudo ls -d /var/lib/* /var/lib/private/*` and decide each entry.
2. After a restore and a day of running, look for data that will be lost. On a
   tmpfs root, `sudo find / -xdev -type f`. On the OVH hosts,
   `sudo btrfs subvolume find-new` on the root subvolume, from the generation of
   the blank snapshot.

## suggested order

1. The `[now]` items, one commit each.
2. Keys and secrets layout, with the fleet assertion and its test.
3. Persistence and disko, proven in a VM for one server and one workstation.
4. SSH, firewall and tailnet changes together.
5. The agent VM.
6. Scripts and docs.
