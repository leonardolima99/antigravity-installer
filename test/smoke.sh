#!/usr/bin/env bash
# test/smoke.sh — instala num HOME-sandbox fake; sudo e caches são mockados via PATH.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SBX="$(mktemp -d)"
trap 'rm -rf "$SBX"' EXIT

export HOME="$SBX/home"
mkdir -p "$HOME" "$SBX/bin"

# Stubs no PATH: sudo (chown é no-op; demais comandos executados de verdade), e caches inertes.
cat > "$SBX/bin/sudo" <<'STUB'
#!/usr/bin/env bash
# chown root:root não funciona sem privilégio real; simula sucesso (lacuna conhecida:
# o chown root real só é validável instalando de verdade — fica no checklist manual).
if [ "$1" = "chown" ]; then exit 0; fi
exec "$@"
STUB
for c in update-desktop-database gtk-update-icon-cache gio xdg-user-dir; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$SBX/bin/$c"
done
chmod +x "$SBX/bin/"*
export PATH="$SBX/bin:$PATH"

# Releases fake: monta um tar com binário antigravity-ide + chrome-sandbox.
REL="$HOME/Downloads/Apps/Antigravity"; mkdir -p "$REL/stage/antigravity-ide"
printf '#!/bin/sh\necho app\n' > "$REL/stage/antigravity-ide/antigravity-ide"
printf '#!/bin/sh\nexit 0\n'   > "$REL/stage/antigravity-ide/chrome-sandbox"
chmod +x "$REL/stage/antigravity-ide/"*
tar -C "$REL/stage" -czf "$REL/Antigravity-ide-9.9.9.tar.gz" antigravity-ide
rm -rf "$REL/stage"

# Config pré-criado (pula o wizard).
mkdir -p "$HOME/.config/antigravity-installer"
bash -c "source '$SCRIPT_DIR/install.sh'; load_config; default_config > '$HOME/.config/antigravity-installer/config'"
bash "$SCRIPT_DIR/install.sh" 9.9.9

# Asserções.
launcher="$HOME/.local/bin/antigravity-ide"
test -x "$launcher" || { echo "FAIL: launcher ausente ou não executável"; exit 1; }
test ! -L "$launcher" || { echo "FAIL: launcher é symlink (esperado script wrapper)"; exit 1; }
grep -q "setsid -f \"$HOME/.local/share/antigravity-ide/antigravity-ide\"" "$launcher" || { echo "FAIL: launcher não desanexa via setsid"; exit 1; }
test -f "$HOME/.local/share/icons/hicolor/512x512/apps/antigravity-ide.png" || { echo "FAIL: ícone ausente"; exit 1; }
test -f "$HOME/.local/share/applications/antigravity-ide.desktop" || { echo "FAIL: .desktop ausente"; exit 1; }
grep -q "Exec=$HOME/.local/bin/antigravity-ide %F" "$HOME/.local/share/applications/antigravity-ide.desktop" || { echo "FAIL: Exec errado"; exit 1; }
# chrome-sandbox deve estar 4755 (sudo mockado executou chmod de verdade).
perm="$(stat -c '%a' "$HOME/.local/share/antigravity-ide/chrome-sandbox")"
[ "$perm" = "4755" ] || { echo "FAIL: sandbox perm=$perm (esperado 4755)"; exit 1; }
echo "SMOKE OK"

# --- bootstrap via RAW_BASE local ---
export RAW_BASE="file://$SCRIPT_DIR/"
bash "$SCRIPT_DIR/bootstrap.sh"
test -x "$HOME/.local/bin/antigravity-installer" || { echo "FAIL: comando global ausente"; exit 1; }
test -f "$HOME/.local/share/antigravity-installer/antigravity-ide.png" || { echo "FAIL: ícone global ausente"; exit 1; }
echo "BOOTSTRAP OK"
