# Máquina Linux abrindo o Windows da AWS

O pacote está em `pacotes/remmina-abnt2/`. O texto de instalação do pacote é `pacotes/remmina-abnt2/LEIA-ME.md`. A senha do Windows não é repetida aqui. Ela fica no lançador do pacote, ou em `AWS_WINDOWS_PASSWORD`, ou em `~/.config/aws-windows-rdp.env`.

## Por que o atalho é o xfreerdp3

O Remmina não replica o teclado que já funciona. `rdp_use_client_keymap` é global em `~/.config/remmina/remmina.pref` e só liga se o valor começa com `1` (`true` é ignorado). O layout também é global. O Remmina não manda `+grab-keyboard`. Sem o grab, `Shift+2` sai `2` e o Ctrl fica no Linux.

Instalar o ícone:

```bash
bash pacotes/remmina-abnt2/install-aws-windows-icon.sh
aws-windows-rdp
```

O script copia `aws-windows-rdp` para `~/.local/bin/` e grava `~/.config/aws-windows-rdp.env`. Usuário `administrator`. Domínio fica sem definir.

Flags que permanecem: `/cert:ignore`, `/kbd:layout:0x00010416` (no FreeRDP 2, `/kbd:0x00010416`), `+grab-keyboard`, `/mouse:grab:on`, `/f`. `/auth-pkg-list:ntlm` só entra se o `xfreerdp3 /help` listar essa opção.

Não se passa `/d:`. Domínio vazio faz o FreeRDP pedir domínio e senha. Não se passa `/args-from:file:`. Clientes antigos tratam esse prefixo como caminho de arquivo.

Sair da tela cheia: Ctrl direito (solta o grab), depois Ctrl+Alt+Enter.

O arquivo `.desktop` fica com `StartupNotify=false`. O script se solta com `setsid`, senão o painel mata a sessão quando o lançador volta. Log: `~/.cache/aws-windows-rdp.log`.

Cliente ausente: `sudo apt install -y freerdp3-x11`.

## Recorte para a área de transferência

No Wayland, `xfce4-screenshooter -r` responde `o modo selecionado não é suportado no Wayland`. `xclip` não alimenta a área de transferência do Wayland.

Pacotes: `python3-dbus`, `python3-gi`, `wl-clipboard`, `xdg-desktop-portal` e o backend da sessão (`xdg-desktop-portal-gnome`, `-kde` ou `-gtk`). A captura pede a área pelo portal e copia com `wl-copy --type image/png`.

No XFCE em X11:

```bash
xfce4-screenshooter -r -s /tmp/recorte.png && xclip -selection clipboard -t image/png -i /tmp/recorte.png
```

## hCaptcha

A site key no git e no Portal é `fe68f0c8-a790-44ee-bddc-a0d4e1649cfe`. O widget usa essa chave. O servidor chama `https://hcaptcha.com/siteverify` com a secret. Secret vazia devolve `Captcha não configurado no servidor.`

A secret deste site não está no git, não está no EC2 e não está no objeto S3 `linx-ux/secrets/HCAPTCHA_SECRET_KEY`. Copiar a publicação da AWS para `https://qa-ux.linx.com.br/3.11-NT/` copia a secret vazia. Uma secret de outro site hCaptcha não verifica.

No `Web.config` do Portal, em `<PortalSettings>`, para testar de verdade:

```xml
<add key="HCaptcha.Enabled" value="true" />
<add key="HCaptcha.SiteKey" value="fe68f0c8-a790-44ee-bddc-a0d4e1649cfe" />
<add key="HCaptcha.SecretKey" value="SECRET_DO_MESMO_SITE" />
```

Para testar sem captcha, `HCaptcha.Enabled` fica `false`.

O que a tela já faz, quando a chave está ligada: o desafio fica na segunda tela, acima dos botões, centralizado, em português. Sem resolver, a senha não autentica e a mensagem é a de captcha inválido, no mesmo estilo das outras mensagens do login. O POST leva `h-captcha-response`.
