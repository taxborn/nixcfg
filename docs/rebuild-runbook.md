# rebuild runbook

The ordered steps for the rebuild. [rebuild.md](./rebuild.md) describes the
target. Nothing here has been run.

## decide first

- [ ] OVH: reinstall in place, or replace the instances. New instances get new
      public IPs, so every Cloudflare record changes (including the DNS-only
      `pds` ones) and so does the Minecraft address your friends use.
- [ ] Outage: freeze every host and export everything before any wipe, or
      export each host right before its turn.
- [ ] Admin age identity. Proposed: one passphrase-wrapped `age1pq1` identity
      per workstation, a recipient of every secret, plus the offline recovery
      identity. The YubiKey cannot stay a recipient.
- [ ] Where the flake update runs, and what stops its key pushing to `main`.
      Tangled SSH keys are account-wide. Branch protection or a bot account,
      neither checked.
- [ ] `albedo-test` (only on the knot), `~/dev/claude-code` (no remote) and the
      non-git folders in `~/dev`: keep, publish privately, or drop.

## 0. now, no downtime

- [ ] Run `just restore-all`. Also restore the PDS database and blobs, the knot,
      Vaultwarden, Paperless and both Minecraft worlds somewhere and open them.
- [ ] Put the PLC rotation key somewhere off Argon.
- [ ] Replace the origin-pull CA
      ([rebuild.md](./rebuild.md#origin-pull-certificate)), then delete
      `~/dev/cloudflare-origin-pull`.
- [ ] Delete `~/dev/nixcfg-ci` and `nixcfg-ci.pub`.
- [ ] Disable the `schedule` trigger in `flake-update.yml` and push that to the
      knot. It still commits to the knot's `main`.
- [ ] Until the rebuild, braxton.is deploys only when you push it to the knot.
- [ ] Check GitHub has every repo, Tungsten's included.
- [ ] Tag `pre-rebuild` and push the tag. Exports need its `secrets/`.
- [ ] Check rsync.net has room for a second set of repositories, and that its
      snapshots cannot be deleted with a borg key.

## 1. new identity

The old YubiKey stays as it is until step 6.

- [ ] Recovery identity. Store it and its passphrase off every machine being
      wiped and off Helium, in two places:

      ```bash
      cd "$(mktemp -d -p "$XDG_RUNTIME_DIR")"
      nix shell nixpkgs#age
      age-keygen -pq -o recovery.key
      age-keygen -y recovery.key > recovery.pub
      age -p -o recovery.key.age recovery.key && shred -u recovery.key
      ```

- [ ] Admin identities, as decided above.
- [ ] On the spare YubiKey: `ed25519-sk` keys for login and for signing. Pick
      and test the forge key (PIV, or a file).
- [ ] Add the new public keys to GitHub, to Tangled, and to rsync.net's bare
      `yubikey` entry beside the old one. Test each.
- [ ] Check you can sign in to GitHub, OVH (and its console), Cloudflare,
      Fastmail, Tailscale and rsync.net without Vaultwarden. Save recovery codes.

## 2. build the new config

This is most of the work. The [change list](./rebuild-changes.md) goes through it
file by file.

- [ ] Impermanence, disko layouts, tailnet policy, agent VM, SSH policy.
- [ ] Move every use of the YubiKey age identity: `common/fleet.nix`, `extras`
      in `secrets.nix`, `age_identity` in the justfile, `restore-keys`,
      `restore-dr`, `borg-maintain`, `home/programs/yubikey.nix`,
      `workstation/default.nix`, [secrets](./secrets.md), [keys](./keys.md).
- [ ] Split `keys/root_<host>.pub`. It is both an age recipient and a known-host
      pin, and those become different keys.
- [ ] New borg paths for both servers, for example `borg2/<host>`.
- [ ] A check that every `.age` file is post-quantum only.
- [ ] Mount Helium's external HDD with `fileSystems`. Do not declare it in
      disko, which formats what it declares.
- [ ] Remove GPG ([rebuild.md](./rebuild.md#git-signing)).
- [ ] Boot every host in a VM, including a reboot.

## 3. offline kit

- [ ] `recovery.key.age` and its passphrase, the PLC key, an encrypted Bitwarden
      export.
- [ ] Old borg passphrases, encrypted to `recovery.pub`.
- [ ] Atuin client key (`atuin key`).
- [ ] An installer USB and a clone of this repo with the `pre-rebuild` tag.
- [ ] Console access to each server.

## 4. before the first wipe

- [ ] Tailnet policy that allows old and new hosts.
- [ ] Add an email receiver for critical alerts and an outside dead-man check.
      With Argon down, ntfy cannot page.
- [ ] `ssh -t helium 'sudo install -d -o taxborn -g users -m 700 /mnt/hdd/restore'`

## 5. each host

Order: Carbon, Tungsten, Helium, agent VM, Argon, Uranium. Finish one before the
next. Tungsten must work as the admin machine before Uranium is wiped.

1. Stop the services that write data. Leave them stopped.
2. `sudo borgmatic create --verbosity 1 --list`
3. From the `pre-rebuild` checkout:

   ```bash
   scripts/export-tarball.sh <helium|rsync> ~/recovery.pub <host>
   ```

   Use `helium` while Helium is still the old install. After it is rebuilt,
   hosts not yet wiped can only back up to rsync.net, so use `rsync`. Helium's
   own export always uses `rsync`. Check the printed archive is the one from
   step 2. The script has been tested only against a stand-in repository.
4. Verify before wiping:

   ```bash
   ssh -o RemoteCommand=none -o RequestTTY=no helium cat /mnt/hdd/restore/<host>.tar.gz.age |
     age -d -i recovery.key.age | tar -tzf - > <host>.files
   grep '^borgmatic/' <host>.files   # one dump per database
   ```

5. Delete the host's old node in Tailscale, so the new one keeps its name.
6. Generate its SSH host keys and age identity on tmpfs, commit the public
   halves, rekey, and install with `nixos-anywhere --extra-files`. This replaces
   steps 1 and 2 of [provisioning](../README.md#provisioning-a-new-host). The
   rest still apply.
7. New borg passphrase and key, authorized on Helium and on rsync.net with the
   forced command and the new path
   ([backups](./backups.md#provisioning-a-host)).
8. Restore (below), reboot, check the service, run `just restore-test <host>`.

Per host:

| host | also |
| --- | --- |
| carbon | spindle: restore its key and database, or re-register and re-add `NIXCFG_PUSH_KEY` and the braxton.is deploy key. New deploy key either way |
| tungsten, uranium, helium | Clear the firmware PK first, so lanzaboote can enroll. Read the [do-not list](../README.md#do-not) before touching Tungsten's BIOS. Workstations enroll FIDO2, Helium its TPM. All get a recovery passphrase |
| helium also | Unplug the external HDD during the install. Check Paperless and the borg repositories after |
| agent VM | Redo the `albedo`, `gh` and `tg` logins. Register its new signing key |
| argon | Lower DNS TTLs beforehand if the IP changes. Update `keys/knot_argon.pub` if the knot's host key changed |

### restore

Decrypt on a workstation, so the recovery key never reaches a server:

```bash
ssh -o RemoteCommand=none -o RequestTTY=no helium cat /mnt/hdd/restore/<host>.tar.gz.age |
  age -d -i recovery.key.age |
  ssh -o RemoteCommand=none -o RequestTTY=no <host> 'umask 077; cat > restore.tar.gz'
```

On the host:

```bash
sudo mkdir -m 700 /persist/restore
sudo tar -xzpf restore.tar.gz -C /persist/restore
```

Stop a service before touching its data. Copy only service state and the home
files you want. Never `/etc`, host keys, Tailscale state or Secure Boot keys.
`export-tar` drops ACLs and extended attributes.

- SQLite: delete the database and its `-wal` and `-shm` files, then
  `sudo cat <dump> | sudo sqlite3 <database>` and fix the ownership.
- PostgreSQL: the new service has already created an empty schema, which
  collides with the dump. List what the dump creates with
  `sudo grep '^CREATE DATABASE' <dump>`, drop those databases, then
  `sudo cat <dump> | sudo -u postgres psql -d postgres`. Existing-role errors
  are expected. Read every other one.

## secrets

| secret | action |
| --- | --- |
| `tranquil-pds.age` | keep `MASTER_KEY`. New `JWT_SECRET` and `DPOP_SECRET` (ends sessions). New SMTP password |
| `tangled/knot.age` | keep `KNOT_MASTER_KEY` with its sealed keys |
| `tangled/spindle-key.age` | keep, or re-register the spindle |
| `borg/*` | new. Keep old passphrases until the old repositories are deleted |
| `cloudflare/dns-token.age` | new token in Cloudflare, revoke the old |
| `tailscale/auth.age` | new tagged or single-use key, or drop the file |
| `vaultwarden.age` | new admin token and SMTP password |
| `paperless.age` | new SMTP password. The restored database keeps the old login, so change it in the app |
| `piper.age` | new ATProto client key and key ID. Rotate the Spotify secret at Spotify |
| `glance.age` | new secret key and password |
| `ntfy.age`, `ntfy/token.age` | new users and tokens, one token per host. Update phones |
| `grafana/*` | new |
| `users/taxborn-password.age` | new, one per host |

SMTP passwords are made in Fastmail. Revoke the old ones there. Passwords
stored in restored databases (Vaultwarden, ntfy, Paperless, Atuin, Minecraft)
and API tokens held inside Vaultwarden were not in `secrets/`. Change the ones
that matter.

## 6. retire

Only after every host has run and passed a restore test from its new
repositories.

- [ ] Delete old borg repositories on both servers, then the tarballs.
- [ ] Remove the old keys from GitHub, rsync.net and Tangled, including
      `nixcfg ci` and the old agent key. Keep old signing keys on Tangled.
- [ ] Remove old tailnet nodes and auth keys.
- [ ] Revoke the old PGP key, after decrypting anything still encrypted to it.
- [ ] Reset the old YubiKey's OpenPGP and PIV applets and enroll it as the
      spare. Never `ykman fido reset`, which breaks every security-key login.

## not verified

- Loading a PIV Ed25519 key with `ssh-add -s`.
- Albedo listening on a non-loopback address.
- Whether `MASTER_KEY` and `KNOT_MASTER_KEY` can be rotated, and what else they
  protect.
- ML-DSA support in your phone and iPad SSH clients.
- A signed commit showing as verified on either forge.
- The export script and restore commands against real data.
