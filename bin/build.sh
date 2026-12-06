#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# === CLI Arguments & Setup ===

required_commands=(
    "awk"
    "base64"
    "dirname"
    "flatpak"
    "flatpak-builder"
    "gpg"
    "mkdir"
    "mv"
    "realpath"
    "rm"
    "sed"
)

readonly SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
readonly REPO_ROOT="$(realpath "${SCRIPT_DIR}/..")"
readonly MANIFEST="${REPO_ROOT}/org.freedesktop.Platform.GL.ps4.yml"
readonly BUILD_DIR="${REPO_ROOT}/build"
readonly OSTREE_DIR="${REPO_ROOT}/repo"
readonly PUBKEY_FILE="${REPO_ROOT}/keys/signing.asc"

BRANCHES=()
REPO_URL="${FLATPAK_REPO_URL:-}"
GPG_KEY_ID="${FLATPAK_GPG_KEY_ID:-}"
GPG_HOMEDIR="${GNUPGHOME:-}"

log_info() {
    printf '[INFO] %s\n' "${1}"
}

log_error() {
    printf '[ERROR] %s\n' "${1}" >&2
}

check_required_commands() {
    local cmd
    for cmd in "${required_commands[@]}"; do
        if ! command -v "${cmd}" >/dev/null 2>&1; then
            log_error "Required command not found: ${cmd}"
            exit 1
        fi
    done
}

usage() {
    cat << 'EOF'
Usage: build.sh [--branch VER]... [--gpg-homedir DIR] [--gpg-key ID]
                [--repo-url URL]

Build the PS4 Mesa Flatpak GL extension and export a signed OSTree repo.
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "${1}" in
            --branch)
                BRANCHES+=("${2}")
                shift 2
                ;;
            --gpg-homedir)
                GPG_HOMEDIR="${2}"
                shift 2
                ;;
            --gpg-key)
                GPG_KEY_ID="${2}"
                shift 2
                ;;
            --help)
                usage
                exit 0
                ;;
            --repo-url)
                REPO_URL="${2}"
                shift 2
                ;;
            *)
                log_error "Unknown argument: ${1}"
                usage >&2
                exit 1
                ;;
        esac
    done
}

# === Build & Export ===

manifest_branch() {
    awk -F"'" '/^branch:/ { print $2; exit }' "${MANIFEST}"
}

build_extension() {
    local branch="${1}"
    local tmp_manifest="${REPO_ROOT}/.manifest-${branch}.yml"
    log_info "Building Flatpak GL extension for branch ${branch}"

    sed \
        --expression="s/^branch: '.*'/branch: '${branch}'/" \
        --expression="s/^runtime-version: '.*'/runtime-version: '${branch}'/" \
        "${MANIFEST}" > "${tmp_manifest}"

    flatpak-builder \
        --disable-rofiles-fuse \
        --force-clean \
        --sandbox \
        --user \
        "${BUILD_DIR}" \
        "${tmp_manifest}"

    rm --force "${tmp_manifest}"
}

set_extension_priority() {
    local meta="${BUILD_DIR}/metadata"
    local tmp="${meta}.tmp"
    # Give GL.ps4 higher priority than GL.default in merged GL directories.
    awk '
        /^priority=/ { next }
        { print }
        /^\[ExtensionOf\]$/ { print "priority=10" }
    ' "${meta}" > "${tmp}"
    mv --force "${tmp}" "${meta}"
}

export_extension() {
    local branch="${1}"
    log_info "Exporting extension branch ${branch} to ${OSTREE_DIR}"

    local -a export_args=()
    if [[ -n "${GPG_HOMEDIR}" ]]; then
        export_args+=("--gpg-homedir=${GPG_HOMEDIR}")
    fi
    if [[ -n "${GPG_KEY_ID}" ]]; then
        export_args+=("--gpg-sign=${GPG_KEY_ID}")
    fi

    flatpak build-export \
        "${export_args[@]}" \
        "${OSTREE_DIR}" \
        "${BUILD_DIR}" \
        "${branch}"
}

update_ostree_repo() {
    log_info "Updating OSTree metadata and generating static deltas"
    local -a update_args=(
        "--generate-static-deltas"
    )
    if [[ -n "${GPG_HOMEDIR}" ]]; then
        update_args+=("--gpg-homedir=${GPG_HOMEDIR}")
    fi
    if [[ -n "${GPG_KEY_ID}" ]]; then
        update_args+=("--gpg-sign=${GPG_KEY_ID}")
    fi
    update_args+=(
        "--prune"
        "--prune-depth=1"
    )

    flatpak build-update-repo "${update_args[@]}" "${OSTREE_DIR}"
}

write_flatpakrepo() {
    if [[ -z "${REPO_URL}" ]]; then
        log_info "Skipping .flatpakrepo generation (no --repo-url set)"
        return 0
    fi

    local repo_file="${OSTREE_DIR}/ps4-gl.flatpakrepo"
    log_info "Writing ${repo_file}"

    {
        printf '[Flatpak Repo]\n'
        printf 'Title=PS4 Mesa GL\n'
        printf 'Url=%s\n' "${REPO_URL}"
        printf 'Comment=PS4-patched Mesa Flatpak GL extension\n'
        if [[ -n "${GPG_KEY_ID}" && -f "${PUBKEY_FILE}" ]]; then
            local key_b64
            key_b64="$(gpg --dearmor < "${PUBKEY_FILE}" | base64 --wrap=0)"
            printf 'GPGKey=%s\n' "${key_b64}"
        fi
    } > "${repo_file}"
}

# === Main ===

parse_args "$@"
check_required_commands

if [[ ${#BRANCHES[@]} -eq 0 ]]; then
    BRANCHES+=("$(manifest_branch)")
fi

mkdir --parents "${OSTREE_DIR}"
for branch in "${BRANCHES[@]}"; do
    build_extension "${branch}"
    set_extension_priority
    export_extension "${branch}"
    rm --force --recursive "${BUILD_DIR}"
done

update_ostree_repo
write_flatpakrepo

log_info "Flatpak repository ready at ${OSTREE_DIR}"
