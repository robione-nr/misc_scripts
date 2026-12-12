#!/usr/bin/env bash
set -euo pipefail

usage() {
    printf 'Usage: %s IMAGE[:TAG] [ARCHIVE.tar|ARCHIVE.tgz]\n' "${0##*/}"
}

if [[ "${1-}" == -h || "${1-}" == --help ]]; then
    usage
    exit 0
fi
if (( $# < 1 || $# > 2 )); then
    usage >&2
    exit 2
fi

image="$1"
if [[ -z "$image" || "$image" == -* || "$image" == *@* ]]; then
    printf 'Provide a Docker image name with an optional tag.\n' >&2
    exit 2
fi

package_tag="${image##*/}"
if [[ "$package_tag" != *:* ]]; then
    image="$image:latest"
    package_tag="$package_tag:latest"
fi

archive="${2-${package_tag/:/-}.tar}"
case "$archive" in
    *.tar|*.tgz) ;;
    *) printf 'Archive filename must end in .tar or .tgz.\n' >&2; exit 2 ;;
esac

if [[ -e "$archive" || -L "$archive" ]]; then
    printf 'Archive already exists: %s\n' "$archive" >&2
    exit 1
fi

temporary_archive="$(mktemp -- "${archive}.tmp.XXXXXX")"
trap 'rm -f -- "$temporary_archive"' EXIT

pulled=false
if ! docker image inspect "$image" >/dev/null 2>&1; then
    docker image pull "$image"
    pulled=true
fi

case "$archive" in
    *.tgz) docker image save "$image" | gzip > "$temporary_archive" ;;
    *.tar) docker image save "$image" > "$temporary_archive" ;;
esac

# Publish the finished archive without replacing an existing file.
mv -nT -- "$temporary_archive" "$archive"
if [[ -e "$temporary_archive" ]]; then
    printf 'Archive already exists: %s\n' "$archive" >&2
    exit 1
fi
printf 'Saved %s\n' "$archive"

if [[ "$pulled" == true ]]; then
    docker image rm "$image"
fi
