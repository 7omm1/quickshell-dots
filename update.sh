#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export LC_COLLATE=C

fail() {
    if [[ $language == es* ]]; then echo "$2" >&2; else echo "$1" >&2; fi
    exit 1
}

clean_tree() {
    local status
    [[ $(git rev-parse --show-toplevel 2>/dev/null) == "$(pwd -P)" ]] ||
        fail "A Git clone is required." "Se requiere un clon Git."
    status=$(git status --porcelain --untracked-files=all)
    [[ -z $status ]] || fail "Local changes detected. Aborting." "Hay cambios locales. Se cancela."
}

select_release() {
    local number='(0|[1-9][0-9]*)' pattern refs hash ref tag chosen target
    pattern="v$number\\.$number\\.$number"
    if [[ $channel == version && ! $version =~ ^${pattern}(-beta[.][1-9][0-9]*)?$ ]]; then
        fail "Invalid version: $version" "Versión inválida: $version"
    fi
    refs=$(git ls-remote --tags --refs origin)
    local -A releases=()
    while read -r hash ref; do
        tag=${ref#refs/tags/}
        [[ $ref == refs/tags/* ]] || continue
        if [[ $channel == version && $tag == "$version" ]] ||
           [[ $channel == stable && $tag =~ ^${pattern}$ ]]; then
            releases["$tag"]=$hash
        fi
    done <<< "$refs"
    (( ${#releases[@]} )) || fail "No matching release on origin. For development use --dev." \
        "No hay una versión coincidente en origin. Para desarrollo usa --dev."
    chosen=$(printf '%s\n' "${!releases[@]}" | sort -V | tail -n 1)
    git fetch --no-tags origin "refs/tags/$chosen"
    [[ $(git rev-parse FETCH_HEAD) == "${releases[$chosen]}" ]] ||
        fail "Tag changed during fetch." "La etiqueta cambió durante la descarga."
    target=$(git rev-parse --verify 'FETCH_HEAD^{commit}')
    if [[ $action == update ]]; then
        git merge-base --is-ancestor HEAD "$target" ||
            fail "Refusing a downgrade or divergent history." "Se rechaza un retroceso o un historial divergente."
    fi
    git cat-file -e "$target:install.sh"
    clean_tree
    echo "$chosen ($target)"
    git checkout --no-overwrite-ignore --detach "$target"
}

main() {
    local language=${LC_ALL:-${LANG:-en}} action=update channel="" version=""
    local -a args=()
    while (( $# )); do
        case $1 in
            --install) action=install ;;
            -u|--update) action=update ;;
            --stable|--dev|--version|--version=*)
                [[ -z $channel ]] || fail "Choose one channel." "Elige un solo canal."
                channel=${1#--}
                if [[ $1 == --version ]]; then version=${2:?TAG}; shift
                elif [[ $1 == --version=* ]]; then channel=version; version=${1#*=}; fi ;;
            --lang) language=${2:?en|es}; shift ;;
            --lang=*) language=${1#*=} ;;
            --no-deps|--deps|--hypr|--no-hypr|--dotfiles|--no-dotfiles|--no-sddm|--sddm|--no-font|--copy|--no-restart|-y|--yes)
                args+=("$1") ;;
            --help|-h)
                echo './update.sh [--stable | --version vX.Y.Z[-beta.N] | --dev] [install.sh options]'
                return ;;
            *) fail "Unknown option: $1" "Opción desconocida: $1" ;;
        esac
        shift
    done
    channel=${channel:-stable}
    clean_tree
    if [[ $action == update ]]; then
        python3 scripts/install-files.py preflight
        args+=(--update)
    fi
    if [[ $channel == dev ]]; then
        git symbolic-ref -q HEAD >/dev/null || fail "Switch to a development branch first." "Cambia primero a una rama de desarrollo."
        git pull --no-tags --ff-only
    else
        select_release
    fi
    export QS_DOTS_SELECTED=1
    exec ./install.sh --lang "${language:0:2}" "${args[@]}"
}

main "$@"
