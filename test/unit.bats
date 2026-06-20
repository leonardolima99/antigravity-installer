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
