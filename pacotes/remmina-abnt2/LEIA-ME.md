# Pacote Remmina / xfreerdp ABNT2

## Por que o xfreerdp3 funciona e o Remmina não

O comando que funciona:

```bash
xfreerdp3 /v:18.231.155.145 /u:administrator /cert:ignore \
  /kbd:layout:0x00010416 +grab-keyboard
```

No código do Remmina:

1. **`rdp_use_client_keymap` é global** (`~/.config/remmina/remmina.pref`), não do arquivo `.remmina`.
2. Só liga se o valor for **`1`**. Se estiver `true`, o Remmina **ignora** (ele testa `s[0] == '1'`).
3. **`rdp_keyboard_layout` também é global** (hex, ex. `00010416`).
4. O Remmina **não implementa** `+grab-keyboard` do FreeRDP.

Por isso editar só o perfil `.remmina` não replica o xfreerdp.

## Correção no Remmina

```bash
# feche o Remmina
bash fix-remmina-shift.sh
```

Ou à mão em `~/.config/remmina/remmina.pref`:

```ini
rdp_use_client_keymap=1
rdp_keyboard_layout=00010416
```

Na UI: **Preferências → RDP** → marcar **Use client keyboard mapping** e layout **Portuguese (Brazilian ABNT2)**.

## Caminho confiável (igual ao que já funciona)

```bash
aws-windows-rdp
# ou:
bash AWS-Windows-xfreerdp.sh
```

Também fica o ícone **AWS Windows (xfreerdp)** no menu de aplicativos.

Host: `18.231.155.145:3389` · usuário `administrator`.
