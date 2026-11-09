#!/usr/bin/env bash
#
# Instala un ajuste para la pantalla negra de Picom al volver de suspensión
# o hibernación. Ejecutar con el usuario de la sesión gráfica, sin sudo:
#   ./fix-suspention.sh
#
# Comprueba las dependencias y el acceso a systemd del usuario y a logind.
# En XDG_CONFIG_HOME (por defecto ~/.config), crea el script
# i3/commands/picom-resume-watch y el servicio de usuario
# systemd/user/picom-resume-watch.service.
# Guarda respaldos si reemplaza archivos con contenido diferente.
# Activa el servicio ahora y para los próximos inicios de sesión.
#
# Al reanudar, el servicio espera dos segundos y envía SIGUSR1 a Picom
# para reinicializarlo y redibujar el escritorio, conservando las ventanas.
# Este ajuste requiere Picom; no cambia NVIDIA, los discos ni la
# configuración de suspensión del sistema.
#
set -euo pipefail

if (( EUID == 0 )); then
    printf 'Ejecuta este script con tu usuario, sin sudo.\n' >&2
    exit 1
fi

for dependency in picom gdbus pkill systemctl bash sleep mkdir mktemp cp cat chmod cmp rm; do
    if ! command -v "$dependency" >/dev/null 2>&1; then
        printf 'Falta la dependencia: %s. Instálala y vuelve a ejecutar el script.\n' "$dependency" >&2
        exit 1
    fi
done

if ! systemctl --user show-environment >/dev/null; then
    printf 'No se pudo conectar con systemd de tu usuario. Ejecuta el script desde tu sesión.\n' >&2
    exit 1
fi

if ! gdbus call --system --dest org.freedesktop.login1 \
    --object-path /org/freedesktop/login1 \
    --method org.freedesktop.DBus.Peer.Ping >/dev/null; then
    printf 'No se pudo acceder a systemd-logind para escuchar la reanudación.\n' >&2
    exit 1
fi

config_directory="${XDG_CONFIG_HOME:-$HOME/.config}"
watcher_path="$config_directory/i3/commands/picom-resume-watch"
service_path="$config_directory/systemd/user/picom-resume-watch.service"
temporary_directory=$(mktemp -d)
trap 'rm -rf -- "$temporary_directory"' EXIT

cat > "$temporary_directory/picom-resume-watch" <<'WATCHER'
#!/usr/bin/env bash
set -euo pipefail

refresh_picom() {
    if /usr/bin/pkill -USR1 -u "$UID" -x picom; then
        printf 'Requested Picom reinitialization.\n'
    fi
}

if [[ "${1:-}" == "--refresh" ]]; then
    refresh_picom
    exit 0
fi

/usr/bin/gdbus monitor --system \
    --dest org.freedesktop.login1 \
    --object-path /org/freedesktop/login1 |
    while IFS= read -r event; do
        case "$event" in
            *"org.freedesktop.login1.Manager.PrepareForSleep (false,)"*)
                # Allow the display driver to finish restoring the screen.
                /usr/bin/sleep 2
                refresh_picom
                ;;
        esac
    done
WATCHER

cat > "$temporary_directory/picom-resume-watch.service" <<'SERVICE'
[Unit]
Description=Refresh Picom after suspend or hibernation

[Service]
Type=simple
ExecStart=/usr/bin/bash "%E/i3/commands/picom-resume-watch"
Restart=always
RestartSec=3

[Install]
WantedBy=default.target
SERVICE

install_file() {
    local source_path=$1 target_path=$2 permissions=$3 backup_path

    if ! cmp -s -- "$source_path" "$target_path"; then
        if [[ -e "$target_path" ]]; then
            backup_path=$(mktemp "${target_path}.backup.XXXXXX")
            cp -p -- "$target_path" "$backup_path"
            printf 'Copia de respaldo: %s\n' "$backup_path"
        fi
        # Preserve any existing Stow symlink when updating the file.
        cat -- "$source_path" > "$target_path"
    fi
    chmod "$permissions" "$target_path"
}

mkdir -p -- "$config_directory/i3/commands" "$config_directory/systemd/user"
install_file "$temporary_directory/picom-resume-watch" "$watcher_path" 755
install_file "$temporary_directory/picom-resume-watch.service" "$service_path" 644

systemctl --user daemon-reload
systemctl --user enable picom-resume-watch.service
systemctl --user restart picom-resume-watch.service
systemctl --user is-active --quiet picom-resume-watch.service

printf '\nAjuste instalado y activo. Picom se refrescará al volver de suspensión o hibernación.\n'
printf 'Comprueba el servicio con: systemctl --user status picom-resume-watch.service\n'
