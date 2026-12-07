# Pacote Remmina ABNT2

Arquivos para o **seu Linux** (não use Remmina dentro do navegador/noVNC).

## Download

- `update-remmina-abnt2.sh` — atualiza todos os `~/.local/share/remmina/*.remmina`
- `AWS-Windows-abnt2.remmina` — perfil RDP estável do host AWS Windows
- `AWS-Windows-xfreerdp.sh` — atalho xfreerdp3/xfreerdp
- `debug-remmina-aws.sh` — abre o perfil e grava log se o Remmina fechar

## Uso

```bash
# 1) Fechar o Remmina
# 2) Copiar o perfil estável
cp AWS-Windows-abnt2.remmina ~/.local/share/remmina/

# 3) (Opcional) atualizar outros perfis RDP
bash update-remmina-abnt2.sh

# 4) Abrir pelo Remmina e preencher a senha do administrator
```

Host: `18.231.155.145` (porta 3389). Usuário: `administrator`.

## Shift+2 vira `2` no Remmina, mas no xfreerdp vira `@`

O xfreerdp manda o Shift (`+grab-keyboard`). O Remmina, em modo scancode, costuma perder o Shift.

No perfil use:

```ini
rdp_use_client_keymap=1
rdp_keyboard_layout=0x00010416
keyboard_grab=1
keyboardhook=1
```

Isso faz o Remmina enviar o caractere local `@` (como o seu teclado ABNT2 já gera) e captura o teclado como o xfreerdp.

Depois de conectar, se ainda falhar: clique na sessão e aperte **Super direito** uma vez (captura; borda verde).

Confirme no Linux local: `setxkbmap -query` deve mostrar `layout: br`.

## Se o Remmina fecha ao abrir AWS Windows

Isso quase sempre é **crash do plugin RDP**, não “desconectar”.

1. Feche o Remmina.
2. Remova opções que derrubam builds antigas no perfil antigo:

```bash
f="$HOME/.local/share/remmina/"*AWS*.remmina
# se houver vários, ajuste o nome
sed -i '/^rdp_map_hardware_keycode=/d' $f
sed -i 's/^keyboard_grab=.*/keyboard_grab=0/' $f
```

3. Ou substitua pelo perfil novo deste pacote (`AWS-Windows-abnt2.remmina`).
4. Rode com log:

```bash
bash debug-remmina-aws.sh
# ou:
G_MESSAGES_DEBUG=all remmina -c ~/.local/share/remmina/AWS-Windows-abnt2.remmina 2>&1 | tee ~/remmina-aws.log
```

5. Alternativa sem Remmina:

```bash
sudo apt install -y freerdp3-x11   # ou freerdp2-x11
bash AWS-Windows-xfreerdp.sh
```

## xfreerdp

```bash
bash AWS-Windows-xfreerdp.sh
# ou: bash AWS-Windows-xfreerdp.sh 18.231.155.145 administrator
```
