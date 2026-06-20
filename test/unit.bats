setup() {
  SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  # source sem executar main (guard BASH_SOURCE protege)
  source "$SCRIPT_DIR/install.sh"
  TESTROOT="$(mktemp -d)"
  RELEASES_DIR="$TESTROOT/releases"
  TARBALL_PATTERN="Antigravity-ide-{version}.tar.gz"
  mkdir -p "$RELEASES_DIR"
}
teardown() { rm -rf "$TESTROOT"; }

@test "tarball_for_version substitui {version}" {
  run tarball_for_version 2.1.4
  [ "$status" -eq 0 ]
  [ "$output" = "$RELEASES_DIR/Antigravity-ide-2.1.4.tar.gz" ]
}

@test "list_versions lista e ordena por versão" {
  : > "$RELEASES_DIR/Antigravity-ide-2.1.4.tar.gz"
  : > "$RELEASES_DIR/Antigravity-ide-2.10.0.tar.gz"
  : > "$RELEASES_DIR/Antigravity-ide-2.2.0.tar.gz"
  run list_versions
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "2.1.4" ]
  [ "${lines[1]}" = "2.2.0" ]
  [ "${lines[2]}" = "2.10.0" ]
}

@test "latest_version retorna a maior" {
  : > "$RELEASES_DIR/Antigravity-ide-2.1.4.tar.gz"
  : > "$RELEASES_DIR/Antigravity-ide-2.10.0.tar.gz"
  run latest_version
  [ "$status" -eq 0 ]
  [ "$output" = "2.10.0" ]
}

@test "latest_version falha sem releases" {
  run latest_version
  [ "$status" -eq 1 ]
}

@test "detect_extracted_root: subpasta única" {
  d="$TESTROOT/x"; mkdir -p "$d/Antigravity/sub"
  run detect_extracted_root "$d"
  [ "$output" = "$d/Antigravity" ]
}

@test "detect_extracted_root: arquivos na raiz" {
  d="$TESTROOT/y"; mkdir -p "$d"; : > "$d/antigravity"; mkdir "$d/locales"
  run detect_extracted_root "$d"
  [ "$output" = "$d" ]
}

@test "render_desktop usa Exec e Icon passados, sem bin/" {
  run render_desktop "/home/u/.local/bin/antigravity-ide" "antigravity-ide"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Exec=/home/u/.local/bin/antigravity-ide %F"* ]]
  [[ "$output" == *"Icon=antigravity-ide"* ]]
  [[ "$output" == *"Name=Antigravity IDE"* ]]
  [[ "$output" != *"/bin/antigravity-ide/bin/"* ]]
}

@test "run_wizard grava config com defaults ao receber Enter" {
  export HOME="$TESTROOT/home"; mkdir -p "$HOME"
  local cfg_dir="$HOME/.config/antigravity-installer"
  local cfg_file="$cfg_dir/config"
  run bash -c "printf '\n\n\n\n\n\n' | { source '$SCRIPT_DIR/install.sh'; CONFIG_DIR='$cfg_dir'; CONFIG_FILE='$cfg_file'; run_wizard; }"
  [ "$status" -eq 0 ]
  [ -f "$cfg_file" ]
  [ "$(wc -l < "$cfg_file")" -eq 6 ]
  grep -qx "RELEASES_DIR=$HOME/Downloads/Apps/Antigravity" "$cfg_file"
  grep -qx "INSTALL_DIR=$HOME/.local/share/antigravity-ide" "$cfg_file"
  grep -qx "BIN_LINK=$HOME/.local/bin/antigravity-ide" "$cfg_file"
  grep -qx "TARBALL_PATTERN=Antigravity-ide-{version}.tar.gz" "$cfg_file"
  grep -qx "DESKTOP_ON_DESKTOP=true" "$cfg_file"
  grep -qx "DESKTOP_IN_MENU=true" "$cfg_file"
}

@test "load_config lê valor com espaço corretamente" {
  local cfg_dir="$TESTROOT/cfgspace"
  local cfg_file="$cfg_dir/config"
  mkdir -p "$cfg_dir"
  printf 'RELEASES_DIR=/tmp/dir com espaco\n' > "$cfg_file"
  CONFIG_DIR="$cfg_dir"
  CONFIG_FILE="$cfg_file"
  load_config
  [ "$RELEASES_DIR" = "/tmp/dir com espaco" ]
}

@test "detect_extracted_root: subpasta única com dotfile retorna dir raiz" {
  d="$TESTROOT/zdot"; mkdir -p "$d/Antigravity"
  : > "$d/.hidden"
  run detect_extracted_root "$d"
  [ "$output" = "$d" ]
}

@test "list_versions: RELEASES_DIR vazio retorna saída vazia e exit 0" {
  run list_versions
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "render_desktop inclui Exec --new-window no Action" {
  run render_desktop "/home/u/.local/bin/antigravity-ide" "antigravity-ide"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Exec=/home/u/.local/bin/antigravity-ide --new-window %F"* ]]
}

@test "--help imprime uso e sai 0" {
  run bash "$SCRIPT_DIR/install.sh" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"--latest"* ]]
  [[ "$output" == *"--reconfigure"* ]]
}
