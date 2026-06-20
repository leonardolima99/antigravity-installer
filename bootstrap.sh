#!/usr/bin/env bash
#
# bootstrap.sh — instala o antigravity-installer como comando global.
# Uso: curl -fsSL <raw>/bootstrap.sh | bash
#
set -euo pipefail

RAW_BASE="${RAW_BASE:-https://raw.githubusercontent.com/leonardolima99/antigravity-installer/main/}"
BIN_DIR="$HOME/.local/bin"
DATA_DIR="$HOME/.local/share/antigravity-installer"

fetch() { # url destino
  if [[ "$1" == file://* ]]; then cp "${1#file://}" "$2"; else curl -fsSL "$1" -o "$2"; fi
}

mkdir -p "$BIN_DIR" "$DATA_DIR"
echo "Baixando install.sh ..."
fetch "${RAW_BASE}install.sh" "$BIN_DIR/antigravity-installer"
chmod +x "$BIN_DIR/antigravity-installer"
echo "Baixando ícone ..."
fetch "${RAW_BASE}assets/antigravity-ide.png" "$DATA_DIR/antigravity-ide.png"

case ":$PATH:" in
  *":$BIN_DIR:"*) : ;;
  *) echo "AVISO: $BIN_DIR não está no PATH. Adicione ao seu shell:"
     # shellcheck disable=SC2016
     echo '  export PATH="$HOME/.local/bin:$PATH"' ;;
esac

echo ""
echo "Pronto. Próximo passo:"
echo "  antigravity-installer"
