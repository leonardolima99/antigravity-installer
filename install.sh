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
  local f base v restore
  restore="$(shopt -p nullglob)"   # salva o estado atual de nullglob
  shopt -s nullglob
  for f in "$RELEASES_DIR/${prefix}"*"${suffix}"; do
    base="$(basename "$f")"
    v="${base#"$prefix"}"; v="${v%"$suffix"}"
    [ -n "$v" ] && printf '%s\n' "$v"
  done | sort -V
  eval "$restore"                  # restaura o estado anterior (não vaza p/ chamadores)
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

# --- funções de logging ---
log()  { printf '%s\n' "$*"; }
warn() { printf 'AVISO: %s\n' "$*" >&2; }
die()  { printf 'ERRO: %s\n' "$*" >&2; exit 1; }

# Carrega CONFIG_FILE (ou defaults) exportando as variáveis.
load_config() {
  if [ -f "$CONFIG_FILE" ]; then
    local key val
    while IFS='=' read -r key val; do
      [ -n "$key" ] || continue
      case "$key" in \#*) continue ;; esac
      printf -v "$key" '%s' "$val"
    done < "$CONFIG_FILE"
  fi
  # aplica defaults para chaves ausentes
  local dkey dval
  while IFS='=' read -r dkey dval; do
    [ -n "$dkey" ] || continue
    [ -n "${!dkey:-}" ] || printf -v "$dkey" '%s' "$dval"
  done < <(default_config)
}

ensure_path_warn() {
  case ":$PATH:" in
    *":$(dirname "$BIN_LINK"):"*) : ;;
    *) warn "$(dirname "$BIN_LINK") não está no PATH. Adicione: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
  esac
}

# Cria o launcher em BIN_LINK: um wrapper que abre o app DESANEXADO do terminal.
# Sem isso, rodar `antigravity-ide` no shell prende o terminal e despeja logs do
# Electron/Chromium. `setsid -f` joga o processo numa nova sessão (sem terminal
# de controle) e libera o shell na hora; o I/O vai para /dev/null.
make_launcher() {
  mkdir -p "$(dirname "$BIN_LINK")"
  cat > "$BIN_LINK" <<LAUNCHER
#!/usr/bin/env bash
# Gerado por antigravity-installer — abre o Antigravity IDE solto do terminal.
exec setsid -f "$INSTALL_DIR/antigravity-ide" "\$@" </dev/null >/dev/null 2>&1
LAUNCHER
  chmod +x "$BIN_LINK"
  log "Launcher: $BIN_LINK -> $INSTALL_DIR/antigravity-ide (desanexado)"
}

install_icon() {
  local src dst
  # resolve o asset nos dois modos (repo clonado ou instalado globalmente)
  if [ -f "$(dirname "$0")/assets/antigravity-ide.png" ]; then
    src="$(dirname "$0")/assets/antigravity-ide.png"
  else
    src="$HOME/.local/share/antigravity-installer/antigravity-ide.png"
  fi
  [ -f "$src" ] || { warn "ícone não encontrado em $src; pulando"; return 0; }
  dst="$HOME/.local/share/icons/hicolor/512x512/apps/antigravity-ide.png"
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  log "Ícone: $dst"
}

install_desktop() {
  local exec_path="$1" content
  content="$(render_desktop "$exec_path" "antigravity-ide")"
  if [ "${DESKTOP_IN_MENU:-true}" = "true" ]; then
    local menu="$HOME/.local/share/applications"
    mkdir -p "$menu"
    printf '%s\n' "$content" > "$menu/antigravity-ide.desktop"
    chmod +x "$menu/antigravity-ide.desktop"
    rm -f "$menu/antigravity.desktop"   # remove concorrente antigo
    log ".desktop no menu: $menu/antigravity-ide.desktop"
  fi
  if [ "${DESKTOP_ON_DESKTOP:-true}" = "true" ]; then
    local desk
    desk="$(xdg-user-dir DESKTOP 2>/dev/null || true)"
    [ -d "$desk" ] || desk="$HOME/Área de trabalho"
    [ -d "$desk" ] || desk="$HOME/Desktop"
    if [ -d "$desk" ]; then
      printf '%s\n' "$content" > "$desk/antigravity-ide.desktop"
      chmod +x "$desk/antigravity-ide.desktop"
      rm -f "$desk/antigravity.desktop"         # remove concorrente antigo na Área de trabalho
      gio set "$desk/antigravity-ide.desktop" metadata::trusted true 2>/dev/null || true
      log ".desktop na Área de trabalho: $desk/antigravity-ide.desktop"
    fi
  fi
}

apply_sandbox() {
  local dir="$1" sb="$1/chrome-sandbox"
  [ -f "$sb" ] || { warn "chrome-sandbox não encontrado em $dir; pulando SUID"; return 0; }
  log ""
  log ">> O próximo passo precisa de sudo (senha)."
  log "   Vou tornar o chrome-sandbox SUID root — exigência do Chromium para o"
  log "   sandbox de segurança funcionar. Comandos:"
  log "     sudo chown root:root $sb"
  log "     sudo chmod 4755     $sb"
  if sudo chown root:root "$sb" && sudo chmod 4755 "$sb"; then
    log "chrome-sandbox configurado (SUID root)."
  else
    warn "sudo recusado/cancelado. O app NÃO abrirá até rodar manualmente:"
    warn "  sudo chown root:root $sb && sudo chmod 4755 $sb"
  fi
}

update_caches() {
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  gtk-update-icon-cache -q -t -f "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
}

do_install() {
  local version="$1" tarball root
  local tmp
  tarball="$(tarball_for_version "$version")"
  [ -f "$tarball" ] || die "tarball não encontrado: $tarball"$'\n'"Versões disponíveis:"$'\n'"$(list_versions || echo '  (nenhuma)')"
  tmp="$(mktemp -d)"
  log "Extraindo $tarball ..."
  if ! tar -C "$tmp" -xzf "$tarball"; then
    rm -rf "$tmp"
    die "falha ao extrair (tar corrompido?). INSTALL_DIR intocado."
  fi
  root="$(detect_extracted_root "$tmp")"
  if [ ! -f "$root/antigravity-ide" ]; then
    rm -rf "$tmp"
    die "binário 'antigravity-ide' não encontrado na raiz extraída ($root)."
  fi
  # só agora substitui o INSTALL_DIR
  rm -rf "$INSTALL_DIR"
  mkdir -p "$(dirname "$INSTALL_DIR")"
  mv "$root" "$INSTALL_DIR" || die "falha ao mover para $INSTALL_DIR — instalação pode estar incompleta. Reinstale."
  rm -rf "$tmp"
  log "Instalado em $INSTALL_DIR"
  make_launcher
  ensure_path_warn
  install_icon
  install_desktop "$BIN_LINK"
  apply_sandbox "$INSTALL_DIR"
  update_caches
  log ""
  log "=== Concluído ==="
  log "Versão:    $version"
  log "App:       $INSTALL_DIR/antigravity-ide"
  log "Comando:   $BIN_LINK"
  log "Sandbox:   $( [ "$(stat -c '%a' "$INSTALL_DIR/chrome-sandbox" 2>/dev/null)" = 4755 ] && echo OK || echo 'PENDENTE (veja avisos)')"
}

usage() {
  cat <<USAGE
antigravity-installer — instalador do Antigravity IDE

Uso:
  antigravity-installer [versão]     instala a versão (ex.: 2.1.4)
  antigravity-installer --latest     instala a maior versão disponível
  antigravity-installer --list       lista versões disponíveis em RELEASES_DIR
  antigravity-installer --reconfigure  roda o wizard de config
  antigravity-installer --help, -h   esta ajuda
  antigravity-installer               (sem args) menu de seleção de versão

Config: $CONFIG_FILE
Obs.: o passo final usa sudo apenas no chrome-sandbox (SUID exigido pelo Chromium).
USAGE
}

run_wizard() {
  mkdir -p "$CONFIG_DIR"
  log "Wizard de configuração (Enter aceita o default):"
  local key val cur ans
  : > "$CONFIG_FILE.tmp"
  # limpa o arquivo temporário e aborta se o usuário cancelar (Ctrl+C)
  trap 'rm -f "$CONFIG_FILE.tmp"; exit 130' INT TERM
  while IFS='=' read -r key val <&3; do
    [ -n "$key" ] || continue
    cur="${!key:-$val}"
    read -r -p "  $key [$cur]: " ans || ans=""
    [ -n "$ans" ] || ans="$cur"
    printf '%s=%s\n' "$key" "$ans" >> "$CONFIG_FILE.tmp"
  done 3< <(default_config)
  mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
  trap - INT TERM
  log "Config salvo em $CONFIG_FILE"
}

choose_version_menu() {
  local versions=() v i
  mapfile -t versions < <(list_versions)
  [ "${#versions[@]}" -gt 0 ] || die "nenhuma versão em $RELEASES_DIR (padrão: $TARBALL_PATTERN)"
  log "Versões disponíveis:" >&2
  for i in "${!versions[@]}"; do printf '  %d) %s\n' "$((i+1))" "${versions[$i]}" >&2; done
  local sel; read -r -p "Escolha [1-${#versions[@]}]: " sel
  [[ "$sel" =~ ^[0-9]+$ ]] && [ "$sel" -ge 1 ] && [ "$sel" -le "${#versions[@]}" ] || die "seleção inválida"
  printf '%s\n' "${versions[$((sel-1))]}"
}

main() {
  local arg="${1:-}"
  case "$arg" in
    --help|-h) usage; exit 0 ;;
    --reconfigure) load_config; run_wizard; exit 0 ;;
  esac
  # carrega config; roda wizard se for a 1ª vez
  if [ ! -f "$CONFIG_FILE" ]; then
    load_config; run_wizard
  fi
  load_config
  case "$arg" in
    --list) list_versions; exit 0 ;;
    --latest) local v; v="$(latest_version)" || die "nenhuma versão disponível"; do_install "$v" ;;
    "") do_install "$(choose_version_menu)" ;;
    -*) die "flag desconhecida: $arg (use --help)" ;;
    *) do_install "$arg" ;;
  esac
}

# Só executa quando rodado diretamente (permite source pelo bats).
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
