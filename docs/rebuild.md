# rebuild from scratch: spec

Status: draft, 2026-12-02. Nothing here has been applied.

Every host is wiped and reinstalled. Goals: declarative, extendable,
impermanent, minimal, and post-quantum where released software allows.
Background and sources are in [pqc.md](./pqc.md).

## decided

- The config repo and its `.age` files stay public.
- Tailscale stays.
- Every service in today's config stays.
- Vaultwarden stays public on Argon, for devices outside the tailnet. Keep
  signups off, and turn on two-factor login for each account.
- No extra VPS. Minecraft `mnb` stays on Argon.
- GPG is dropped. Git signs with SSH keys.
- The coding agent moves into an always-on VM on Helium.

Kept from today: flake-parts, one file per service, `homelab.nix`, and no
enable switches or profiles.

## before wiping anything

- [ ] Decrypt the old secrets you need, borg passphrases first, into an offline
      bundle encrypted to a new post-quantum age identity. Leave the YubiKey
      untouched until restores are verified.
- [ ] Run `just restore-all`. Test a restore of the PDS database and blobs, the
      knot, Vaultwarden, Paperless and both Minecraft worlds.
- [ ] Keep a copy of the data outside rsync.net, Helium and Uranium.
- [x] Add your own PLC rotation key, first in the list. Done 2026-12-02,
      `did:key:zDnaetyay3Shhixd3zguwC7gpfMQ7PaeQu9C6pWDufhRd9AUn` (P-256). The
      private half is in Vaultwarden.
- [ ] Put a second copy of it offline. Vaultwarden runs on Argon with the PDS.
- [ ] Delete `~/dev/cloudflare-origin-pull`. It holds the origin-pull CA key
      unencrypted. Nothing reads it. Keep a copy of `upload-leaf.sh`.
- [ ] Leave rsync.net, Helium's external HDD and Uranium's backup SSD alone
      until the new hosts are restored and checked.

**Restore per service, never all of `/etc` or `/var/lib`.** That would bring
back old host keys, Tailscale identities and Secure Boot keys.

Values that must be restored: the PDS `MASTER_KEY` and `KNOT_MASTER_KEY`, with
their data. Also restore Atuin's client encryption key from a workstation, or
the server dump is unreadable. The spindle's P-256 key must be restored too,
unless you re-register the spindle. Whether the two master keys can be rotated is not yet researched. Generate
everything else new, including borg repositories and passphrases. Change
passwords and API tokens at the provider. The old ones are in public classical
ciphertext.

Servers have no LUKS, so they cannot be wiped cryptographically. Sanitize
Helium's devices and replace the OVH instances. Workstations can use
`cryptsetup erase`.

## placement

| host | trust | services |
| --- | --- | --- |
| argon | identity and data | PDS, knot, Vaultwarden, Atuin, ntfy, Glance, Piper, Minecraft `mnb` |
| carbon | untrusted | spindle, Minecraft `mavs-updated`, braxton.is |
| helium | backups and home data | borg server, Paperless, monitoring, agent VM |
| helium guest `agent` | untrusted | Albedo |
| tungsten, uranium | workstations | unchanged |

Constraints, measured on 2026-12-02:

- Carbon has 11 GiB. Its Minecraft server holds 5.1 GiB and one spindle job
  takes up to 4.6 GiB. A second 5 GiB server does not fit, so `mnb` stays on
  Argon behind its sandbox.
- braxton.is stays on Carbon. It runs whatever CI built, so it belongs with CI.

The weekly flake update must push a branch for review, not `main`. Today a
compromised CI job on Carbon can change what every host deploys next.

## impermanence

Root is emptied on every boot, with `/nix` and `/persist` kept. Use
[preservation](https://github.com/nix-community/preservation) or impermanence,
at the cost of one input. `/home` stays persistent on workstations.

- OVH hosts roll `/` back to a blank btrfs snapshot in the initrd. A tmpfs root
  is too tight on Carbon, which had 5.3 GiB available against spindle jobs of
  up to 4.6 GiB, and keeps Docker state and CI builds under `/`.
- Other hosts can use tmpfs `/`.
- `/persist` needs `neededForBoot = true`. Point `age.identityPaths` at the
  `/persist/...` path itself, not at a bind mount of it.
- The initrd is already systemd-based on every host. This nixpkgs has removed
  the scripted one.

Persist on every host:

- `/var/lib/nixos` (uid and gid maps)
- `/etc/machine-id`
- SSH host keys and the age identity, available before secrets activate
- `/var/lib/tailscale`, `/var/lib/systemd` (timers, linger), `/var/log`
- `/var/lib/NetworkManager`, `/var/lib/alloy`, `/var/lib/borgmatic`
- each service's state, including `/var/lib/private`, `/var/lib/postgresql` and
  `/var/lib/caddy`

Workstations also need `/var/lib/sbctl`, `/etc/luks/*.key`, Bluetooth, fwupd
and libvirt state.

This list is a start. Build the final one from each host's evaluated services
and a listing of `/var/lib`.

- [ ] Add a check that fails when a unit's `StateDirectory` is not persisted.
      It will not catch services that write elsewhere, so test a reboot after a
      restore on every host.
- [ ] Back up `/persist` (and `/home`). Rework the excludes for the new paths,
      and keep the dump staging path out of them. See
      [backups](./backups.md#databases).
- [ ] A tmpfs root uses RAM. Check that nothing large writes outside persisted
      paths, such as Nix builds and spindle clones.

## disks

| class | layout |
| --- | --- |
| workstations | mdraid, LUKS2 `aes-xts-plain64` with `--key-size=512`, FIDO2 on both YubiKeys, recovery passphrase, lanzaboote |
| helium | LUKS2 bound to the TPM with Secure Boot, so it reboots unattended. Recovery passphrase. External HDD declared in disko |
| OVH | no LUKS. Unlocking needs SSH in early boot and protects little against the provider |

## keys and secrets

| key | where | note |
| --- | --- | --- |
| user SSH, hardware | `ed25519-sk` on the primary YubiKey | OpenSSH agent, not gpg-agent |
| user SSH, post-quantum | `mldsa44-ed25519` file per workstation | passphrase. `ssh-agent` accepts it (tested) |
| host SSH | ed25519 and ML-DSA, no RSA | pin both |
| host age | native `age1pq1`, one per host | |
| recovery age | offline, passphrase-wrapped `age1pq1` | |
| forge SSH | plain `ssh-ed25519`, never authorized on servers | Tangled and the knot advertise neither `sk-ssh-ed25519` nor ML-DSA |
| git signing | `ed25519-sk` on the YubiKey, used for nothing else | neither forge verifies ML-DSA. See below |
| borg client | ML-DSA, one per host | |

The forge key keeps pushes to `origin` and the flake update working. Prefer it
hardware-bound: an Ed25519 key in a YubiKey PIV slot, loaded with `ssh-add -s`.
`ykman` offers the algorithm. Loading it into OpenSSH through PKCS#11 is not
tested. The fallback is a passphrase-protected file key. Limit it to the forge
hosts with `IdentitiesOnly`.

- Under `publickey,publickey`, each connection needs a touch, and
  `just update <host>` opens several. Add `ControlMaster auto` and
  `ControlPersist` for the fleet hosts.
- Servers require `publickey,publickey` for your user, scoped with
  `Match LocalPort 22` so borg on 2200 keeps working.
- Authorize only the primary YubiKey's SSH key. Two `sk` keys together would
  satisfy the requirement with nothing post-quantum. If the primary is lost,
  use the console.
- Stay on agenix. Give each host its own password hash and ntfy token.
- Add a check that every `.age` file has only post-quantum stanzas. age rejects
  mixing, but accepts a file with classical recipients alone.

Install: generate each host's SSH and age keys beforehand, commit the public
halves, encrypt to them, and inject the private halves with
`nixos-anywhere --extra-files` into `/persist`. The private keys pass through
the workstation, so generate them on tmpfs and delete them after.

## git signing

Checked on 2026-12-02 by reading source, not by pushing a signed commit.

- GitHub's verification library,
  [ssh_data](https://github.com/github/ssh_data/blob/main/lib/ssh_data/public_key.rb),
  accepts `ssh-ed25519` and `sk-ssh-ed25519`. It has no ML-DSA.
- Tangled (core at `f0dba63`) accepts both in profile settings
  (`web/src/lib/api/settings.ts`) and verifies both in knotmirror, which builds
  `ssh-key` with ed25519 and ECDSA only. No ML-DSA.
- Tangled matches the **committer** email to your account, then looks for the
  key on that profile with `sign` usage or no usage set
  (`web/src/lib/api/repoIndex.ts`).
- Tangled checks on each view. Removing an old key from the profile unverifies
  its commits, so leave retired signing keys there. GitHub
  [keeps a record](https://docs.github.com/en/authentication/managing-commit-signature-verification/about-commit-signature-verification)
  made at push time, so old GPG-signed commits stay verified there.

Signatures stay classical until a forge verifies ML-DSA. Each signed commit
needs a touch, so a rebase of many commits needs many. Pushing still uses the
forge key, because the SSH servers do not accept `sk` keys.

- [ ] Add the public key to GitHub as a signing key and to Tangled with `sign`
      usage. Add the spare YubiKey's key too.
- [ ] Set `gpg.format = "ssh"`, `signing.key` and
      `gpg.ssh.allowedSignersFile`, as `albedo.nix` already does for the agent.
- [ ] Push one signed commit and check the badge on both forges.

Removing GPG:

- [ ] Delete `modules/home/programs/gpg.nix` (including the scdaemon
      `disable-ccid` workaround), `keys/pgp.asc` and its row in
      [keys](./keys.md), `homelab.owner.gpgKey` and its option,
      `services.gpg-agent`, and the `yk-restart` and `yk-resocket` aliases.
- [ ] Update the git and gpg notes in [desktop](./desktop.md).
- [ ] Before resetting the YubiKey's OpenPGP applet, decrypt anything still
      encrypted to the old PGP key.
- [ ] For the rsync.net fingerprint check in [backups](./backups.md), use
      `nix shell nixpkgs#gnupg`.

## tailscale

Tailscale's WireGuard is not post-quantum. That is accepted. SSH and TLS inside
it protect themselves, and plain HTTP (Loki, metrics) does not.

- [ ] Keep the policy file in this repo.
- [ ] Remove `--ssh` and stop trusting all of `tailscale0`. Open ports per
      service.
- [ ] Single-use or tagged auth keys. Prefer none left in the repo.
- [ ] `useRoutingFeatures = "client"` unless a host is an exit node.
- [ ] Address hosts by MagicDNS name, or reassign today's addresses.

| source | may reach |
| --- | --- |
| workstations | SSH everywhere, all web vhosts, knot 2222, helium 2200 and Loki |
| phone, iPad | web vhosts |
| servers | helium 2200 and Loki |
| helium | metrics ports on every host |
| argon | node_exporter (9100) on every host, for Glance |
| `tag:ci` (carbon) | helium 2200 and Loki, knot 2222 for the update branch |
| `tag:agent` | knot 2222, helium 2200 |

Check that your phone and iPad SSH clients support ML-DSA, if you use them for
SSH.

## agent VM

A VM on Helium is acceptable only with the boundary below, because the same
machine holds every host's second backup. Helium has KVM, 8 threads and about
13 GiB available. The agent peaked near 210 MiB in one mostly idle day, which
says nothing about builds. Start at 6 GiB and 4 vCPUs and adjust.

Mechanism: [microvm.nix](https://github.com/microvm-nix/microvm.nix), one more
input. A container shares the kernel and is not enough for arbitrary code.

Required:

- [ ] The tap interface is not trusted. Helium drops all input from it except
      what DHCP and DNS need. The guest reaches helium 2200 only through its
      own tailnet connection, by relay or by allowing its WireGuard UDP to
      Helium's tailscaled. `allowedTCPPorts` is global today, so port 22
      must be scoped to other interfaces.
- [ ] The guest cannot reach the home LAN or Helium's own addresses, including
      its tailnet address by way of the bridge.
- [ ] No shared directories beyond a read-only store and the guest's own state.
      The guest needs its own writable store overlay, since Albedo runs Nix
      builds and `direnv`.
      No USB passthrough, since the backup disk is USB.
- [ ] The guest has its own tailnet node, tagged `tag:agent`.
- [ ] Its forge credentials cannot push to `main` of this repo.
- [ ] Verify from inside the guest that 22 on Helium, Paperless, Grafana and
      the borg paths are unreachable. 2200 answers only its forced command.

Changes that follow:

- Albedo must listen on the guest's address instead of loopback. Check that
  `--local` allows it. Helium's Caddy proxies to it and keeps the 403 rule for
  other devices. The guest never gets the Cloudflare token.
- The guest becomes a sixth entry in `homelab.hosts`, so its database dump and
  backups work like any host's. That touches `secrets.nix`, rsync.net's
  `authorized_keys`, restore coverage, monitoring and the build loop in
  `.tangled/workflows/flake-update.yml`, which names hosts.
- `albedo.nix` loses the `agent-egress` chain once the VM firewall replaces it.
- Its logins (`albedo`, `gh`, `tg`) are redone by hand.

## order

1. **Mirror code to GitHub.** Repoint `origin` there and drop the knot push URL.
   Keep a `pre-rebuild` tag, since exporting old archives needs the old
   `secrets/`.
2. **New identity on the spare YubiKey.** Add its keys to GitHub, rsync.net and
   Tangled. The primary stays untouched until step 8. Check every account login
   works without Vaultwarden. Make the recovery age identity.
3. **Build and VM-test the new config.** Nothing is down yet.
4. **Offline kit.** Recovery identity and PLC rotation key somewhere off Argon
   and Uranium, an encrypted Bitwarden export, old borg passphrases, an
   installer USB and a local clone of this repo.
5. **Tailnet policy**, allowing old and new hosts.
6. **Freeze, back up and export.** Old hosts cannot back up to a rebuilt
   Helium (new host key, new `authorized_keys`). So either freeze every host and
   export every tarball before any wipe, which is one long outage, or export the
   hosts after Helium from rsync.net.
7. **Rebuild:** Carbon, Tungsten, Helium, agent VM, Argon, Uranium. Restore and
   reboot test after each. Unplug Helium's external HDD during its install.
   Tungsten must work as the admin machine before Uranium goes. Give new borg
   repositories new paths, so they do not collide with the old ones.
8. **Retire** old borg repositories, keys and tailnet nodes. Then reset the old
   primary and enroll it as the spare.

YubiKey resets:

- Do not run `ykman fido reset`. It breaks every WebAuthn and U2F login,
  GitHub included. New `ed25519-sk` keys do not need it.
- Reset OpenPGP only after GitHub and rsync.net accept the new key.
- Reset PIV only after the old borg passphrases are in the recovery bundle. It
  is the only thing that decrypts the old `.age` files once hosts are wiped.

Helium holds the second backup copy and Argon's data depends on it, so do not
start Helium without a verified third copy.

## origin-pull certificate

The old CA key was kept on disk, so it is also in `/home` backups and
snapshots. Replace the CA. Work on tmpfs:

```bash
cd "$(mktemp -d -p "$XDG_RUNTIME_DIR")"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout ca.key -out ca.pem \
  -subj '/O=biscuits.at/CN=cloudflare-origin-pull-2'
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout leaf.key -out leaf.pem \
  -subj '/O=biscuits.at/CN=cloudflare-origin-pull-leaf-2' -CA ca.pem -CAkey ca.key \
  -addext basicConstraints=critical,CA:FALSE -addext extendedKeyUsage=clientAuth
openssl verify -CAfile ca.pem leaf.pem
rm ca.key
```

Keep `leaf.key` and `leaf.pem` until step 2 is done.

1. Append `ca.pem` to `keys/cloudflare-origin-pull.pem`, so it holds both CAs.
   Deploy it to argon and carbon.
2. Only when **both** run it, upload the leaf to the `biscuits.at` and
   `braxton.is` zones with `upload-leaf.sh`. Check the sites load. A host
   without the new CA answers 525.
3. Remove the old CA from the file, deploy, and delete the old certificate in
   Cloudflare. Delete `leaf.key`.

## what this replaces in pqc.md

Phases 1 to 3 become key generation and new values at install. Phase 4 becomes
the format options above. Phase 5 still applies to the new config.
