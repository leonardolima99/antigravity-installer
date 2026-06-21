# Antigravity IDE Installer

Instalador por-usuário (sem root, exceto o passo do sandbox) do **Antigravity IDE** para Linux, distribuível via `curl | bash`.

## Instalação rápida

```bash
curl -fsSL https://raw.githubusercontent.com/leonardolima99/antigravity-installer/main/bootstrap.sh | bash
antigravity-installer
```

O bootstrap instala o comando `antigravity-installer` em `~/.local/bin`. Coloque seus `.tar.gz` do Antigravity em `~/Downloads/Apps/Antigravity` (configurável no wizard).

## Uso

| Comando                               | Ação                              |
| ------------------------------------- | --------------------------------- |
| `antigravity-installer`               | menu de seleção de versão         |
| `antigravity-installer 2.1.4`         | instala a versão 2.1.4            |
| `antigravity-installer --latest`      | instala a maior versão disponível |
| `antigravity-installer --list`        | lista versões em `RELEASES_DIR`   |
| `antigravity-installer --reconfigure` | roda o wizard de config           |
| `antigravity-installer --help`        | ajuda                             |

Config em `~/.config/antigravity-installer/config`.

## Por que precisa de sudo?

O único passo privilegiado torna o `chrome-sandbox` **SUID root** como exigência do Chromium. Sem isso o app aborta com _"The SUID sandbox helper binary was found, but is not configured correctly"_. Os comandos exatos, executados ao final da instalação:

```bash
sudo chown root:root ~/.local/share/antigravity-ide/chrome-sandbox
sudo chmod 4755     ~/.local/share/antigravity-ide/chrome-sandbox
```

Nenhum outro passo usa privilégio. Se você cancelar o `sudo`, a instalação termina mas o app não abre até rodar os comandos acima manualmente.

## Notas

- O comando instalado chama-se `antigravity-ide`, mesmo nome do binário interno do app (o tar traz `antigravity-ide` na raiz). Esse nome também evita colidir com o produto "Antigravity 2.0" do Google.
- O instalador sobrescreve `~/.local/share/antigravity-ide`. Rollback = reinstalar de um `.tar.gz` antigo.
- Sem dependência de `npx`/asar em runtime; o ícone vem empacotado no repo.
