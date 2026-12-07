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

## Ícone na barra de tarefas

```bash
cd ~/Downloads   # ou a pasta onde salvou o pacote
bash install-aws-windows-icon.sh
```

Depois: menu de aplicativos → procure **AWS Windows** → botão direito → **Adicionar aos favoritos** / **Fixar na barra**.

O atalho roda:

`xfreerdp3 /v:18.231.155.145 /u:administrator /cert:ignore /kbd:layout:0x00010416 +grab-keyboard /mouse:grab:on /f`

Sair da tela cheia: **Ctrl direito**, depois **Ctrl+Alt+Enter**.

## Caminho confiável (igual ao que já funciona)

```bash
aws-windows-rdp
# ou:
bash AWS-Windows-xfreerdp.sh
```

Também fica o ícone **AWS Windows** no menu de aplicativos.

Host: `18.231.155.145:3389` · usuário `administrator`.

## Ctrl+A (selecionar tudo) não funciona

No **Remmina** isso é esperado: ele não faz `+grab-keyboard`, então o Ctrl muitas vezes fica no Linux/Remmina e não chega no Windows.

Use o **xfreerdp3**:

```bash
xfreerdp3 /v:18.231.155.145 /u:administrator /cert:ignore \
  /kbd:layout:0x00010416 +grab-keyboard /mouse:grab:on
```

Depois de conectar:

1. Clique **uma vez** dentro da área do Windows (foco na sessão).
2. Confirme que o teclado está capturado (`+grab-keyboard`).
3. Só então teste **Ctrl+A**.

Se o Ctrl ainda for engolido no Linux (ex.: atalho do GNOME), rode em tela cheia:

```bash
xfreerdp3 /v:18.231.155.145 /u:administrator /cert:ignore \
  /kbd:layout:0x00010416 +grab-keyboard /mouse:grab:on /f
```

No Remmina, se insistir: **Preferências → RDP** com `rdp_use_client_keymap=1`, tecla anfitriã **não** pode ser Ctrl (use Super), e depois de conectar aperte a tecla de **capturar teclado**. Mesmo assim o Ctrl+A costuma falhar — prefira xfreerdp.
