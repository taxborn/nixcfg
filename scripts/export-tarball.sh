#!/usr/bin/env bash
# Export each host's latest borg archive as an age-encrypted tarball on Helium.
# Run from a workstation, in a checkout that still has the old secrets/.
#
# usage: export-tarball.sh <rsync|helium> <recipient-file> <host>...
set -euo pipefail

if (($# < 3)); then
    echo "usage: $0 <rsync|helium> <recipient-file> <host>..." >&2
    exit 2
fi
source_repo=$1
recipients=$(realpath "$2")
shift 2

identity=${AGE_IDENTITY:-$HOME/.config/age/yubikey-identity.txt}
dest=${EXPORT_DEST:-/mnt/hdd/restore}
sshopts=(-o RemoteCommand=none -o RequestTTY=no)

umask 077
scratch=$(mktemp -d "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/borg-export.XXXXXXXX")
pass=$scratch/pass
trap 'shred -u "$pass" 2>/dev/null || true; rmdir "$scratch"' EXIT

for host in "$@"; do
    case "$source_repo" in
        rsync)
            url=ssh://rsync-backup/./borg/$host
            rsh=ssh
            remote=borg14
            ;;
        helium)
            if [[ $host == helium ]]; then
                echo "helium's own repository is root-owned, use rsync for it" >&2
                exit 1
            fi
            url=ssh://taxborn@helium/mnt/hdd/borg/$host
            rsh="ssh ${sshopts[*]}"
            remote=/run/current-system/sw/bin/borg
            ;;
        *)
            echo "unknown source: $source_repo" >&2
            exit 2
            ;;
    esac

    (cd secrets && agenix -d "borg/$host/passphrase.age" -i "$identity") >"$pass"
    [[ -s $pass ]]

    borg() {
        nix shell nixpkgs#borgbackup -c env \
            BORG_PASSCOMMAND="cat $pass" BORG_RSH="$rsh" \
            BORG_RELOCATED_REPO_ACCESS_IS_OK=yes borg "$@"
    }

    archive=$(borg list --remote-path "$remote" --last 1 --format '{archive}{NL}' "$url")
    [[ -n $archive ]]
    echo "$host: exporting $archive"

    out=$dest/$host.tar.gz.age
    borg export-tar --remote-path "$remote" "$url::$archive" - |
        gzip |
        nix shell nixpkgs#age -c age -R "$recipients" |
        ssh "${sshopts[@]}" helium "umask 077 && cat > $out.part"
    # Renamed only after the whole pipeline succeeded.
    ssh "${sshopts[@]}" helium "mv $out.part $out && ls -lh $out"
done
