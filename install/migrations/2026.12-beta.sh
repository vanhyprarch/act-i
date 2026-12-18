#!/usr/bin/env bash
# Act I 2026.12-beta — one-time changes for boxes coming from 2026.12-alpha* (run by
# bin/act1-update as root, after the packages, the repository and act1-setup; argument: the
# Act I user name). Running it twice does no harm.
#
# Since the beta, LibreELEC x CB1's kernel and Kodi are Act I's only ones (docs/STATUS.md,
# "BETA PLAN"):
# 1. Kodi data folders. Until alpha3 each app had a folder for Arch's Kodi 21 (~/.kodi-APP) and
#    one for CB1's Kodi, used while the Dolby Vision kernel ran (~/.kodi-APP-dv). Per app, the
#    folder of the mode the box is in now (the running kernel) is kept under the plain name; the
#    other one is kept as ~/.kodi-APP.before-beta (removed at a later release). A kept Kodi 21
#    folder is upgraded by Kodi 22 at its first start; Act I's skins in it are rebuilt.
# 2. Boot entries: Act I's kernel by default, Arch's kernel as the rescue entry, no CachyOS entry
#    (bin/act1-kernel setup).
# 3. Packages that left Act I: Kodi 21 and its add-on, the CachyOS kernel (their dependencies
#    stay: they may serve other software).
# 4. pacman's pinned packages (IgnorePkg) as in config/pacman/README.md: nvidia-utils joins them
#    (NVIDIA's userspace must match Act I's NVIDIA modules).
set -u
user=${1:?usage: 2026.12-beta.sh USER}
home=$(getent passwd "$user" | cut -d: -f6)
[[ -n "$home" && -d "$home" ]] || { echo "2026.12-beta: no home for $user" >&2; exit 1; }
act1="$home/act1"
say() { echo "2026.12-beta: $*"; }

# ---- 1. Kodi data folders ----
if uname -r | grep -q act1-dv; then mode=dv; else mode=standard; fi
say "Kodi folders: the box runs the $mode kernel"
for app in jellyfin plex kodi; do
    plain="$home/.kodi-$app" dv="$home/.kodi-$app-dv" backup="$home/.kodi-$app.before-beta"
    rm -rf "$home/.kodi-$app-dv.seeding"          # a copy interrupted before alpha3's first start
    [[ -d "$dv" ]] || continue                    # nothing to merge (or done already)
    if [[ -e "$backup" ]]; then
        say "$app: $backup exists already, left as it is ($dv kept too)"
        continue
    fi
    if [[ $mode == dv ]]; then
        # the folder in use is the "-dv" one; links in it into the plain folder (Act I's
        # remembered choices, service.act1) become real copies before that folder moves away
        if [[ -d "$plain" ]]; then
            while IFS= read -r -d '' link; do
                target=$(readlink -f "$link") || continue
                case "$target" in
                    "$plain"/*) rm "$link"; cp -a "$target" "$link"
                                say "$app: ${link#"$home"/} is now a copy" ;;
                esac
            done < <(find "$dv" -type l -print0)
            mv "$plain" "$backup" && say "$app: Kodi 21 folder kept as ${backup#"$home"/}"
        fi
        mv "$dv" "$plain" && say "$app: ${dv#"$home"/} is now ${plain#"$home"/}"
        # JellyCon's server-listing caches keep their own absolute path (the "-dv" one): Kodi's
        # log fills with FileNotFoundError until they are rebuilt, so they go (JellyCon refills
        # them from the server; its own "clear cache" does the same)
        rm -f "$plain"/userdata/addon_data/plugin.video.jellycon/cache_*.pickle*
    else
        # the plain folder (Kodi 21) is the one in use: Kodi 22 upgrades it at its first start
        mv "$dv" "$backup" && say "$app: Dolby Vision folder kept as ${backup#"$home"/}"
        rm -rf "$plain/addons/skin.act1" "$plain/addons/skin.act1.jellyfin"   # rebuilt on CB1's Estuary
    fi
done

# ---- 2. boot entries ----
if [[ -x "$act1/bin/act1-kernel" ]]; then
    python3 "$act1/bin/act1-kernel" setup || say "warning: boot entries not changed (act1-kernel setup failed)"
fi

# ---- 3. packages that left Act I ----
gone=()
for p in kodi-gles kodi-addon-inputstream-adaptive linux-cachyos-rc linux-cachyos-rc-headers; do
    pacman -Q "$p" >/dev/null 2>&1 && gone+=("$p")
done
if ((${#gone[@]})); then
    say "removing ${gone[*]}"
    pacman -R --noconfirm "${gone[@]}" || say "warning: could not remove ${gone[*]}"
fi
# ---- 4. pinned packages ----
pinned=$(sed -n 's/^ *IgnorePkg *= *//p' "$act1/config/pacman/README.md" | head -1)
if [[ -n "$pinned" ]] && ! grep -qx "IgnorePkg   = $pinned" /etc/pacman.conf; then
    sed -i "s/^#\?IgnorePkg *=.*/IgnorePkg   = $pinned/" /etc/pacman.conf && say "pacman: pinned packages updated"
fi
say "done"
