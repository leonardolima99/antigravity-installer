#!/usr/bin/env bash
#
# antigravity-installer — instalador por-usuário do Antigravity IDE.
#
# ATENÇÃO (sudo): este script executa DOIS comandos `sudo` no final, e SOMENTE
# sobre o binário chrome-sandbox, para torná-lo SUID root:
#     sudo chown root:root <INSTALL_DIR>/chrome-sandbox
#     sudo chmod 4755     <INSTALL_DIR>/chrome-sandbox
# O Chromium EXIGE esse SUID; sem ele o app aborta com
# "The SUID sandbox helper binary was found, but is not configured correctly".
# Nenhum outro passo precisa de privilégio. Veja a seção do README.
#
set -euo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/antigravity-installer"
# shellcheck disable=SC2034  # usada nas Tasks 2 e 3
CONFIG_FILE="$CONFIG_DIR/config"

# --- defaults de config (chave=valor) ---
default_config() {
  cat <<CFG
RELEASES_DIR=$HOME/Downloads/Apps/Antigravity
INSTALL_DIR=$HOME/.local/share/antigravity-ide
BIN_LINK=$HOME/.local/bin/antigravity-ide
TARBALL_PATTERN=Antigravity-ide-{version}.tar.gz
DESKTOP_ON_DESKTOP=true
DESKTOP_IN_MENU=true
CFG
}

# Caminho do tarball de uma versão (não checa existência).
tarball_for_version() {
  local version="$1"
  printf '%s/%s\n' "$RELEASES_DIR" "${TARBALL_PATTERN/\{version\}/$version}"
}

# Lista versões disponíveis em RELEASES_DIR, ordenadas por sort -V.
list_versions() {
  local prefix="${TARBALL_PATTERN%%\{version\}*}"
  local suffix="${TARBALL_PATTERN##*\{version\}}"
  local f base v
  shopt -s nullglob
  for f in "$RELEASES_DIR/${prefix}"*"${suffix}"; do
    base="$(basename "$f")"
    v="${base#"$prefix"}"; v="${v%"$suffix"}"
    [ -n "$v" ] && printf '%s\n' "$v"
  done | sort -V
  shopt -u nullglob
}

latest_version() {
  local v; v="$(list_versions | tail -n1)"
  [ -n "$v" ] || return 1
  printf '%s\n' "$v"
}

# Detecta a raiz real do conteúdo extraído.
detect_extracted_root() {
  local dir="$1" entries=() e
  for e in "$dir"/* "$dir"/.[!.]*; do [ -e "$e" ] && entries+=("$e"); done
  if [ "${#entries[@]}" -eq 1 ] && [ -d "${entries[0]}" ]; then
    printf '%s\n' "${entries[0]}"
  else
    printf '%s\n' "$dir"
  fi
}

# Conteúdo do .desktop (Exec aponta para o symlink, que existe).
render_desktop() {
  local exec_path="$1" icon="$2"
  cat <<DESKTOP
[Desktop Entry]
Name=Antigravity IDE
Comment=Editor de código Antigravity
GenericName=Text Editor
Exec=$exec_path %F
Icon=$icon
Type=Application
StartupNotify=true
StartupWMClass=antigravity-ide
Categories=Utility;TextEditor;Development;IDE;
MimeType=text/plain;inode/directory;
Actions=new-empty-window;

[Desktop Action new-empty-window]
Name=New Empty Window
Name[pt_BR]=Abrir nova janela
Exec=$exec_path --new-window %F
Icon=$icon
DESKTOP
}

main() {
  : # implementado nas Tasks 2 e 3
}

# Só executa quando rodado diretamente (permite source pelo bats).
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
