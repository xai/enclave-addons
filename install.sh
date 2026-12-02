#!/usr/bin/env bash
# Install enclave add-ons from this repository onto the local machine.
#
# Usage: ./install.sh [--enable] <add-on>...
#
# Extensions (features/, tools/, commands/) are copied into the enclave user
# extension root. Installing is not activating: an opt-in feature stays inactive until
# it is listed in the global enclave config, and this script only does that
# when asked with --enable. Without it, the feature is on the machine and
# every session decides for itself with `enclave --features "+<name>"` --
# which is what you want for a toolchain only some sessions need.
#
# `~/.config/enclave/config.json` is the user's file either way; the script
# prints what to add rather than assuming. Features whose spec carries an
# `# x-install-mode: per-run` comment are never enabled from here at all,
# not even with --enable.
#
# Command extensions (commands/) ship host commands only. They never reach an
# image, so they are available immediately, no rebuild or enabling needed.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "$(uname -s)" in
    Darwin) CONFIG_ROOT="$HOME/Library/Application Support/org.eclipse.enclave/config" ;;
    *)      CONFIG_ROOT="${XDG_CONFIG_HOME:-$HOME/.config}/enclave" ;;
esac
EXT_ROOT="$CONFIG_ROOT/extensions"
CONFIG_FILE="$CONFIG_ROOT/config.json"

list_addons() {
    local kind_dir dir
    for kind_dir in features tools commands; do
        for dir in "$SCRIPT_DIR/$kind_dir"/*/; do
            [ -f "${dir}spec.yaml" ] && printf '  %-20s (%s)\n' "$(basename "$dir")" "${kind_dir%s}"
        done
    done
    # The last test above is routinely false (commands/lib/ has no spec), and a
    # lister has no business reporting that as failure: errexit would take down
    # a caller that only wanted to print usage.
    return 0
}

usage() {
    echo "Usage: $(basename "$0") [--enable] <add-on>..."
    echo
    echo "Options:"
    echo "  -e, --enable   also activate installed opt-in features in"
    echo "                 $CONFIG_FILE"
    echo "                 (default: install only, and print how to activate)"
    echo "  -h, --help     this message"
    echo
    echo "Available add-ons:"
    list_addons
}

# Echo the kind directories (features|tools|commands) containing the named
# extension, one per line. $1 may be qualified ("features/<name>",
# "tools/<name>", "commands/<name>") to force a single kind; a bare name
# matches every kind it exists in (a feature and a tool may legitimately share
# a name, e.g. neovim).
find_extension() {
    local name="$1" kinds="features tools commands" kind_dir found=1
    case "$name" in
        features/*|tools/*|commands/*) kinds=${name%%/*}; name=${name#*/} ;;
    esac
    for kind_dir in $kinds; do
        if [ -f "$SCRIPT_DIR/$kind_dir/$name/spec.yaml" ]; then
            echo "$kind_dir"
            found=0
        fi
    done
    return "$found"
}

# A plain user command of the same name wins over a command extension, so a
# copy left behind by an older install.sh (which put commands there) would
# silently keep running instead of the extension just installed.
warn_shadowing_user_command() {
    local name="$1" kind path
    for kind in host session; do
        path="$CONFIG_ROOT/commands/$kind/$name"
        if [ -e "$path" ] || [ -L "$path" ]; then
            echo "Warning: $path takes precedence over the extension." >&2
            echo "         Remove it to use the extension: rm \"$path\"" >&2
        fi
    done
}

# Add "+<name>" to the features array in the global config, creating the
# config file if needed. Only the features array is touched; all other keys
# are preserved. Idempotent.
enable_feature() {
    local name="$1" entry="+$1" tmp

    # enclave treats a missing or blank config file the same way: no config.
    if [ ! -f "$CONFIG_FILE" ] || ! grep -q '[^[:space:]]' "$CONFIG_FILE"; then
        printf '{ "features": ["%s"] }\n' "$entry" > "$CONFIG_FILE"
        echo "Enabled '$name' in $CONFIG_FILE (created)"
        return 0
    fi

    if command -v jq >/dev/null 2>&1; then
        tmp="$(mktemp)"
        if ! jq --arg f "$entry" \
            '.features = ((.features // []) | if index($f) then . else . + [$f] end)' \
            "$CONFIG_FILE" > "$tmp" 2>/dev/null; then
            rm -f "$tmp"
            manual_enable_hint "$entry"
            return 1
        fi
        mv "$tmp" "$CONFIG_FILE"
    elif command -v python3 >/dev/null 2>&1; then
        if ! python3 - "$CONFIG_FILE" "$entry" <<'PY'
import json, sys
path, entry = sys.argv[1], sys.argv[2]
try:
    with open(path) as f:
        cfg = json.load(f)
except ValueError:
    sys.exit(1)
if not isinstance(cfg, dict):
    sys.exit(1)
features = cfg.setdefault("features", [])
if not isinstance(features, list):
    sys.exit(1)
if entry not in features:
    features.append(entry)
with open(path, "w") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
PY
        then
            manual_enable_hint "$entry"
            return 1
        fi
    else
        echo "Warning: neither jq nor python3 found; add \"$entry\" to the" >&2
        echo "\"features\" array in $CONFIG_FILE manually." >&2
        return 0
    fi
    echo "Enabled '$name' in $CONFIG_FILE"
}

manual_enable_hint() {
    echo "Error: could not update $CONFIG_FILE (invalid JSON, or \"features\"" >&2
    echo "is not an array). The file was left unchanged; add \"$1\" to its" >&2
    echo "\"features\" array manually." >&2
}

# Return 0 if the global config's features array already activates <name>,
# either as "<name>" or as the additive "+<name>". An explicit "-<name>"
# is not activation. Returns 1 when the answer cannot be determined (no
# config, unreadable JSON, no jq and no python3) -- the caller only uses
# this to phrase a message, never to decide what to write.
feature_enabled() {
    local name="$1"
    [ -f "$CONFIG_FILE" ] || return 1

    if command -v jq >/dev/null 2>&1; then
        jq -e --arg n "$name" \
            '((.features // []) | (index($n) // index("+" + $n))) != null' \
            "$CONFIG_FILE" >/dev/null 2>&1
    elif command -v python3 >/dev/null 2>&1; then
        python3 - "$CONFIG_FILE" "$name" <<'PY'
import json, sys
path, name = sys.argv[1], sys.argv[2]
try:
    with open(path) as f:
        cfg = json.load(f)
except (OSError, ValueError):
    sys.exit(1)
features = cfg.get("features") if isinstance(cfg, dict) else None
if not isinstance(features, list):
    sys.exit(1)
sys.exit(0 if name in features or "+" + name in features else 1)
PY
    else
        return 1
    fi
}

# How to activate a feature this script installed but left inactive. Both
# routes are the user's to take; neither needs another run of this script.
activation_hint() {
    local name="$1"
    echo "  for selected sessions: enclave --features \"+$name\" --rebuild"
    echo "  or for every session:  add \"+$name\" to the \"features\" array in"
    echo "                         $CONFIG_FILE"
}

install_addon() {
    local arg="$1" name kinds kind_dir src dest spec status=0

    name=$arg
    case "$arg" in
        features/*|tools/*|commands/*) name=${arg#*/} ;;
    esac

    if ! kinds="$(find_extension "$arg")"; then
        echo "Error: unknown add-on '$arg'" >&2
        echo >&2
        echo "Available add-ons:" >&2
        list_addons >&2
        return 1
    fi

    # A bare name installs every kind it matches; qualify as features/<name>,
    # tools/<name>, or commands/<name> to pick one.
    for kind_dir in $kinds; do
        src="$SCRIPT_DIR/$kind_dir/$name"
        dest="$EXT_ROOT/$kind_dir/$name"
        spec="$src/spec.yaml"

        mkdir -p "$(dirname "$dest")"
        rm -rf "$dest"
        cp -R "$src" "$dest"
        [ -f "$dest/install.sh" ] && chmod +x "$dest/install.sh"
        echo "Installed ${kind_dir%s} '$name' to $dest"

        if [ "$kind_dir" = commands ]; then
            echo "'$name' is available immediately as: enclave $name"
            warn_shadowing_user_command "$name"
            continue
        fi
        needs_rebuild=1

        if grep -Eq '^kind:[[:space:]]*mixin' "$spec"; then
            if grep -Eq '^defaultEnabled:[[:space:]]*true' "$spec"; then
                echo "'$name' is enabled by default; no config change needed"
                activated=1
            elif grep -Eq '^#[[:space:]]*x-install-mode:[[:space:]]*per-run' "$spec"; then
                if [ "$enable" -eq 1 ]; then
                    echo "'$name' is a per-run feature; not enabled in the global config," \
                         "not even with --enable."
                else
                    echo "'$name' is a per-run feature; not enabled in the global config."
                fi
                echo "Select it per run with: enclave --features \"+$name\" --rebuild"
            elif [ "$enable" -eq 1 ]; then
                if enable_feature "$name"; then
                    activated=1
                else
                    status=1
                fi
            elif feature_enabled "$name"; then
                echo "'$name' is already enabled in $CONFIG_FILE; left as it is"
                activated=1
            else
                echo "'$name' is installed but not enabled. To activate it:"
                activation_hint "$name"
            fi
        else
            echo "'$name' is a tool; run it with: enclave --tool $name"
        fi
    done

    return "$status"
}

# --enable may appear anywhere; add-on names never start with a dash.
enable=0
names=()
for arg in "$@"; do
    case "$arg" in
        -e|--enable) enable=1 ;;
        -h|--help)   usage; exit 0 ;;
        -*)
            echo "Error: unknown option '$arg'" >&2
            echo >&2
            usage >&2
            exit 2
            ;;
        *) names+=("$arg") ;;
    esac
done

if [ "${#names[@]}" -eq 0 ]; then
    usage >&2
    exit 1
fi

failed=0
needs_rebuild=0
activated=0
for name in "${names[@]}"; do
    install_addon "$name" || failed=1
done
[ "$failed" -eq 0 ] || exit 1

echo
if command -v enclave >/dev/null 2>&1; then
    enclave validate-extensions
fi
if [ "$activated" -eq 1 ]; then
    echo "Done. Run 'enclave --rebuild' to bake the enabled extensions into the image"
    echo "(or 'enclave update --rebuild' to rebuild without starting a session)."
elif [ "$needs_rebuild" -eq 1 ]; then
    echo "Done. Nothing was added to $CONFIG_FILE, so the"
    echo "default image is unchanged. Select what you installed per session"
    echo "(--features \"+<name>\" / --tool <name>), with --rebuild the first time."
else
    echo "Done."
fi
