video_player () {
    command -v mpv >/dev/null 2>&1 || { echo "mpv no está instalado" >&2; return 127; }

    for url in "$@"; do
        mpv --really-quiet --osd-level=0 --profile=sw-fast --vo=tct --ao=pulse --ytdl-format="best[height<=480][acodec!=none]/best[acodec!=none]" -- "$url"
    done
}

search_region="CL"

_get_request () {
    _base_url=$1
    shift
    case "$_base_url" in
        */api/v1/*)
            case "$_base_url" in
                *[?]*) _base_url="${_base_url}&hl=es" ;;
                *) _base_url="${_base_url}?hl=es" ;;
            esac
            ;;
    esac
    curl -f "$_base_url" -s -L "$@" \
        -H "User-Agent: $useragent" \
        -H "Accept-Language: es-CL,es;q=0.9,en;q=0.5" \
        --compressed
}

external_menu () {
    tr -s '[:blank:]' ' ' | remove_ansi_escapes | rofi -dmenu -i -l 24 -p "$1"
}
