# post-quantum migration: audit and spec

Status: draft, 2026-12-02. Nothing here has been applied.

## why now, and how sure we are

[Filippo Valsorda's analysis](https://words.filippo.io/nsa-advisory/) of the
2026-12-01 NSA advisory reads it as: 256-bit elliptic curves (P-256, X25519,
Ed25519) are likely broken or weaker than thought, RSA-3072+ and P-384 are an
acceptable stopgap, and ML-KEM and ML-DSA should be adopted now. The NSA press
release itself returned HTTP 403 when fetched, so every NSA claim here is
secondhand through that post. A separate statement it quotes says there is no
"immediate and widespread threat".

Order of work follows from that. Confidentiality of data an attacker can record
today comes first. Authentication comes second, because forging a signature
only helps an attacker while the key is still trusted.

## threat that already applies

`taxborn/nixcfg` is public on GitHub, and `secrets/` is in its history. Every
`.age` file is wrapped to ssh-ed25519 host keys (X25519) and a P-256 YubiKey
recipient. Both are in the affected class.

**Assume every secret value committed so far can eventually be decrypted.**
Rekeying protects future versions only. The values themselves have to be
rotated after the rekey (phase 3). Rewriting git history does not help.

## audit

| area | today | verdict | action |
| --- | --- | --- | --- |
| agenix secrets | X25519 and P-256 recipients | exposed, public | phases 1 to 3 |
| LUKS | `aes-xts-plain64`, `--key-size=256` | no public-key crypto. This is AES-128, since XTS halves the key | phase 4 |
| LUKS unlock | FIDO2 hmac-secret, random keyfiles | symmetric, fine | none |
| SSH key exchange | `mlkem768x25519-sha256` on GitHub, rsync.net, Tangled, knot, argon, helium | done | none |
| TLS key exchange | X25519MLKEM768 on pds, vw, braxton.is, docs, ntfy, Fastmail SMTP | done | none |
| TLS certificates | ECDSA P-256 | no post-quantum WebPKI option | watch |
| SSH host keys | RSA-4096, ed25519, ML-DSA all generated. Only ed25519 pinned | partial | phase 5 |
| SSH user key | the OpenPGP card's ed25519 auth subkey, through gpg-agent | exposed to forgery | phase 5 |
| SSH over tailnet port 22 | Tailscale SSH, authorised by tailnet identity | your keys are not used | decision below |
| borg client keys | 5 × ed25519, private halves in public ciphertext | exposed | phases 3 and 5 |
| borg repositories | repokey, symmetric | fine | none |
| git signing | RSA-4096 OpenPGP subkey | not named by NSA, interim OK | keep |
| WireGuard (tailnet) | X25519, [no post-quantum mode](https://tailscale.com/docs/concepts/post-quantum-cryptography) | exposed | accept, see below |
| Secure Boot | UEFI signatures | no post-quantum option | accept |
| Cloudflare origin pull | Cloudflare CA, key type not checked | theirs to change | watch |
| Nix binary caches | ed25519 signatures | upstream | watch |
| ATProto (PDS, spindle, piper) | secp256k1 and P-256 | protocol-defined | watch |
| web logins and passkeys on the YubiKey | classical | per site | watch |

Not post-quantum findings, but seen during the audit: the three servers and
Helium's external HDD have no LUKS. Borg encrypts the archives on that HDD and
nothing else.

### accepted: tailnet traffic

SSH and HTTPS inside the tunnel negotiate their own hybrid key exchange and
stay protected. Plain HTTP over the tailnet does not. The Loki push
(`monitoring/client.nix`) ships logs this way, and Prometheus scrapes are
likely the same. Recording it requires being on the path of the WireGuard
packets. Wrapping these in TLS is possible later work.

## PGP, GPG and what to do with the YubiKey

OpenPGP is the standard. PGP was the original program. GPG (GnuPG) is the free
implementation you run.

**Do not reset the YubiKey.** There is nothing post-quantum to put on it, and a
reset locks you out:

| applet | what breaks |
| --- | --- |
| OpenPGP | SSH login to every host (the SSH key is the auth subkey), git signing |
| PIV | `agenix` decryption, restore and borg maintenance recipes |
| FIDO2 | LUKS unlock on both workstations, web passkeys and 2FA |

- Firmware 5.7.4 has no post-quantum algorithm. Yubico's next hardware is in
  [beta](https://www.yubico.com/pqc-beta-program/).
- GnuPG 2.4.9 has no post-quantum support. Newer releases have partial,
  opt-in support for [RFC 9980](https://www.rfc-editor.org/rfc/rfc9980.txt)
  and a separate LibrePGP Kyber format. Card support is unverified.
- Your RSA-4096 signing key is in the stopgap class, which is better than
  moving signing to an ed25519 SSH key. ML-DSA commit signing works locally with
  SSHSIG, but GitHub and Tangled are unlikely to verify it yet.

Keep git signing as it is until the forges or the hardware move. Treat the RSA
encryption subkey as retired: move anything you still need out of PGP
encryption into PQ age.

## decisions taken

1. SSH to your own OpenSSH servers requires the YubiKey key **and** a
   passphrase-protected `ssh-mldsa44-ed25519` file key.
2. agenix recovery is an offline, passphrase-wrapped, software PQ age identity,
   on released software. Revisit when
   [age-plugin-yubikey](https://github.com/str4d/age-plugin-yubikey) releases
   hybrid identities (unreleased as of 0.5.1).
3. LUKS re-encryption downtime or slowness is acceptable.
4. A spare YubiKey exists.

## phases

Order matters. Each phase leaves a working way in.

### phase 0: safety net

- [ ] Find the spare. Enroll it as a second FIDO2 LUKS token on both
      workstations and as 2FA wherever the primary is registered.
- [ ] Confirm a LUKS recovery passphrase exists on `cryptroot`, `games` and
      `backup`. Store it offline.
- [ ] For SSH on the spare, load the **same** auth subkey from your offline
      backup, so both cards present one public key (see phase 5 for why).
- [ ] Back up both workstations. Run `just restore-all`.
- [ ] Confirm the OVH console and the `taxborn` password work on each server.

### phase 1: PQ identities (nothing removed)

age refuses to mix post-quantum and classical recipients in one file. Tested
with 1.3.2, the version this flake builds, against ssh-ed25519, X25519 and the
current YubiKey recipient. So a file changes over all at once.

- [ ] On each host: `age-keygen -pq -o /var/lib/agenix/host.key`, mode 0400.
      Commit the public half as `keys/age_<host>.pub`.
- [ ] Offline recovery identity: `age-keygen -pq | age -p -o recovery.age`.
      Two copies on separate media. Commit `keys/age_recovery.pub`.
- [ ] Add the new path to `age.identityPaths` **alongside** the SSH key, in
      `common` and `workstation`. Deploy all five hosts. Tungsten was
      unreachable during the audit.
Tested on 2026-12-02 with the flake's `agenix` 0.18.0 and throwaway keys.
Encrypting to two `age1pq1` recipients, decrypting, rekeying and decrypting
with a passphrase-wrapped identity all worked. agenix also warns that
`secrets.nix` discovery is deprecated, which is separate work.

`keys/root_<host>.pub` stays as the SSH host pin. It stops being a recipient.
Check that `/var/lib/agenix` is not needed to open the backup that holds it:
recovery must go through the offline identity.

### phase 2: switch recipients

**Gate.** Before rekeying, confirm on every host that the key file exists and
that the running configuration lists it in `age.identityPaths`.
`users/taxborn-password.age` goes to every host and `mutableUsers` is false, so
a host that rebuilds without a working identity loses its password file and
`sudo` locks out. Tungsten is the likely one to miss.

- [ ] `secrets/secrets.nix`: use `age_<host>.pub` and `age_recovery.pub`.
- [ ] `modules/nixos/common/fleet.nix`: the assertion reads the same files.
- [ ] `cd secrets && agenix -r -i ~/.config/age/yubikey-identity.txt`. The old
      YubiKey identity opens the old files one last time.
- [ ] Verify every file starts with only post-quantum stanzas.
- [ ] Change how `restore-keys`, `restore-dr` and `borg-maintain` get their
      identity. They decrypt many times (`restore-keys` alone does ten), and a
      wrapped identity prompts every time. Decrypt it once into tmpfs, point
      `AGE_IDENTITY` at that file, and delete it afterwards:

      ```
      (umask 077; age -d recovery.age > "$XDG_RUNTIME_DIR/recovery.key")
      AGE_IDENTITY="$XDG_RUNTIME_DIR/recovery.key" just restore-keys
      rm "$XDG_RUNTIME_DIR/recovery.key"
      ```
- [ ] `nix flake check`, deploy, then `just restore-all`.
- [ ] Remove the SSH key and YubiKey stub from `age.identityPaths`.
- [ ] Update `docs/secrets.md`, `docs/keys.md` and provisioning in the README.
      New hosts need an age key as well as an SSH host key.

### phase 3: rotate values

Everything below was in public classical ciphertext.

| secret | note |
| --- | --- |
| `cloudflare/dns-token` | revoke and reissue. Do first |
| `tailscale/auth` | revoke the old key in the admin console. Do first |
| SMTP logins (PDS, paperless) | reissue at Fastmail |
| `piper` | Spotify secret and ATProto client key |
| `users/taxborn-password` | choose a new password, not just a new hash |
| `ntfy`, `ntfy/token` | both files, Argon rebuilds first |
| `vaultwarden`, `glance`, `paperless`, `grafana/admin-password` | change in the app too where it is stored there |
| `grafana/secret-key` | re-encrypts stored data source credentials. Read Grafana's procedure |
| `tranquil-pds` JWT and DPoP | logs sessions out |
| `tranquil-pds` `MASTER_KEY` | **research first.** It wraps every account signing key. A careless change loses the instance |
| `tangled/knot` | **research first**, it unseals stored keys |
| `tangled/spindle-key` | new key, check what must be re-registered |
| `borg/*/ssh_key` | new keys as ML-DSA (phase 5) |
| `borg/*/passphrase` | `borg key change-passphrase` on every repository. It re-wraps the same data key, so it helps only if no one has copied the repository |

`braxton-is-deploy`'s private half is on the Tangled spindle, not in this repo.

### phase 4: LUKS

AES-128 is not practically breakable by Grover's algorithm. This is margin and
CNSA alignment, and it is cheap.

- [ ] `sudo cryptsetup luksDump <device>` on each volume. Record the real key
      size, PBKDF, keyslots and tokens. The audit could not read headers.
- [ ] Set `--key-size=512` in `modules/disko/btrfs-luks-raid1.nix`
      (`defaultExtraFormatArgs`). This affects new installs only.
- [ ] Back up headers (`cryptsetup luksHeaderBackup`) offline.
- [ ] One volume at a time, `games` first as the least valuable:
      `sudo cryptsetup reencrypt --cipher aes-xts-plain64 --key-size 512 <device>`.
      `games` and `backup` unlock by keyfile only, so add
      `--key-file /etc/luks/<name>.key`.
- [ ] Rehearse on a loop device first. On `cryptroot`, expect to lose the FIDO2
      keyslot. Unlock with the recovery passphrase and re-enroll both YubiKeys
      with `systemd-cryptenroll`.
- [ ] Reboot test, then `scripts/luks-crypto-bench.sh`.
- [ ] Destroy old header backups once confirmed. They open the old volume key.

Devices: `cryptroot` is `/dev/md127` on Uranium today (check
`/dev/md/data`), plus the `games` and `backup` partitions. Tungsten has
`cryptroot` only.

### phase 5: SSH

Server support for ML-DSA user keys, from `server-sig-algs`:

| endpoint | ML-DSA user key |
| --- | --- |
| your OpenSSH (22, helium:2200) | yes |
| rsync.net | yes |
| GitHub, Tangled, knot | not advertised |

- [ ] `ssh-keygen -t mldsa44-ed25519` per workstation, with a passphrase.
      `gpg-agent` refuses to hold it (tested with 2.4.9, "agent refused
      operation"), and it is your SSH agent. Add the file as an `IdentityFile`
      and expect a passphrase prompt per connection, or run a second agent.
      Settle this before turning on the requirement.
- [ ] Add the public halves to `users.users.<name>.openssh.authorizedKeys`.
      Test login with each key.
- [ ] Then require both:

      ```
      Match LocalPort 22 User taxborn
        AuthenticationMethods publickey,publickey
      ```

      Do not drop `LocalPort 22`. Borg clients log in to Helium as
      `taxborn` on 2200 with one key. Without it, every backup to Helium stops.
- [ ] Keep exactly one classical user key authorised. `publickey,publickey`
      asks for any two different keys, not one of each algorithm. Two ed25519
      keys (two YubiKeys) would satisfy it without anything post-quantum.
- [ ] Pin `/etc/ssh/ssh_host_mldsa44_ed25519_key.pub` in `common/ssh.nix` and
      put `ssh-mldsa44-ed25519` first in `HostKeyAlgorithms`. By default it is
      last.
- [ ] Drop the RSA host key from `services.openssh.hostKeys`.
- [ ] New ML-DSA borg client keys. Helium reads them from the repo. rsync.net's
      `authorized_keys` is edited by hand, then `just rsync-keys-check`. Add
      the new line before removing the old.
- [ ] Add your ML-DSA key to rsync.net and teach
      `scripts/rsync-authorized-keys.sh` about it, or it reports drift.

Keep a root session or console open while changing `sshd`. Never test the
`Match` block on all servers at once.

## open decisions

- **Tailscale SSH.** With `--ssh` on, tailnet port 22 skips `sshd`, so "require
  both" protects only public 22. Recommendation: set `--ssh=false` in
  `extraSetFlags` once phase 5 works, so `sshd` answers on the tailnet too.
  Check that workstation access and `just update <host>` still work, and
  update `docs/network.md`.
- **Phone and iPad.** Do their SSH clients support ML-DSA? If not, they lose
  access under "require both".
- **Spare YubiKey.** Is there an offline backup of the PGP subkeys? If not, the
  spare gets its own keys and only one is authorised for SSH at a time.
- **This file.** Pushing it publishes a list of what is not yet
  rotated. Consider finishing phases 1 to 3 first.

## revisit when

- age-plugin-yubikey releases hybrid identities.
- A post-quantum YubiKey ships, with OpenSSH or PIV support for it.
- GitHub, Tangled or knot accept `ssh-mldsa44-ed25519`.
- Tailscale ships a post-quantum mode.
- Public CAs issue ML-DSA certificates.
- News that classical attacks on RSA or elliptic curves have improved. That
  moves phases 3 and 5 from soon to immediately.
