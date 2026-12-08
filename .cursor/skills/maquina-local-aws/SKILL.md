---
name: maquina-local-aws
description: Drive the local Linux desktop as a Cursor agent against the AWS Windows IIS host. Use for RDP, ABNT2 keyboard, Wayland screenshots, hCaptcha on QA 3.11, and the published pentest status.
---

# Máquina local — AWS Windows

## Connect

From the repo:

```bash
bash pacotes/remmina-abnt2/install-aws-windows-icon.sh
aws-windows-rdp
```

Defaults: host `18.231.155.145`, user `administrator`, domain omitted. Password comes from `AWS_WINDOWS_PASSWORD` or `~/.config/aws-windows-rdp.env`. The package default is in `pacotes/remmina-abnt2/aws-windows-rdp`.

Flags that must stay: `/cert:ignore`, `/kbd:layout:0x00010416` (or `/kbd:0x00010416` on FreeRDP 2), `+grab-keyboard`, `/mouse:grab:on`, `/f`. Add `/auth-pkg-list:ntlm` only when `xfreerdp3 /help` lists that option.

Do not pass `/d:` (empty domain prompts). Do not pass `/args-from:file:` (older FreeRDP opens that string as a filename).

Exit fullscreen: Right Ctrl, then Ctrl+Alt+Enter.

If the toolbar icon opens and closes, reinstall so `StartupNotify=false` is in the desktop file and the script detaches with `setsid`. Log: `~/.cache/aws-windows-rdp.log`.

Missing client: `sudo apt install -y freerdp3-x11`.

Remmina is not the path for ABNT2 or Ctrl. `rdp_use_client_keymap` is global in `~/.config/remmina/remmina.pref` and only turns on when the value starts with `1`. Remmina has no `+grab-keyboard`.

## Open the apps on the Windows host

On the Windows desktop, not from the public internet:

- Portal `http://localhost:8172/`
- Application `http://localhost:8174/`
- Service `http://localhost:1710/`

IIS files: `C:\Linx Program Files\Linx Framework 6.0.0\Portal\Web.config` (and `Application`, `Service`).

SSM when AWS keys are on the local machine:

```bash
aws ssm send-command --region sa-east-1 \
  --instance-ids i-0a266494b999c1b81 \
  --document-name AWS-RunPowerShellScript \
  --parameters 'commands=["Write-Output ok"]'
```

## Screenshot to the clipboard

Wayland rejects `xfce4-screenshooter -r` (`o modo selecionado não é suportado no Wayland`). Use the portal:

```bash
sudo apt install -y python3-dbus python3-gi wl-clipboard xdg-desktop-portal xdg-desktop-portal-gnome xclip
```

Use `xdg-desktop-portal-kde` or `xdg-desktop-portal-gtk` instead of the GNOME backend when that is the session. Then run:

```bash
python3 - << 'PY'
import subprocess, sys
from urllib.parse import unquote
import dbus
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
portal = dbus.Interface(
    bus.get_object("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop"),
    "org.freedesktop.portal.Screenshot",
)
loop = GLib.MainLoop()
out = {"uri": None, "code": 1}

def on_response(response, results):
    out["code"] = int(response)
    if int(response) == 0 and "uri" in results:
        out["uri"] = str(results["uri"])
    loop.quit()

handle = portal.Screenshot(dbus.Dictionary({"interactive": True, "modal": True}, signature="sv"))
bus.add_signal_receiver(on_response, signal_name="Response",
    dbus_interface="org.freedesktop.portal.Request", path=str(handle))
print("Escolha a área na janela que abriu e confirme.")
loop.run()
if out["code"] != 0 or not str(out["uri"]).startswith("file://"):
    sys.exit("Captura cancelada ou o portal não devolveu a imagem.")
data = open(unquote(out["uri"][len("file://"):]), "rb").read()
subprocess.run(["wl-copy", "--type", "image/png"], input=data, check=True)
print("Imagem copiada.")
PY
```

X11 XFCE only:

```bash
xfce4-screenshooter -r -s /tmp/recorte.png && xclip -selection clipboard -t image/png -i /tmp/recorte.png
```

## hCaptcha for QA 3.11

Site key `fe68f0c8-a790-44ee-bddc-a0d4e1649cfe` is already in `<PortalSettings>`. Put the matching hCaptcha secret in `HCaptcha.SecretKey`. There is no stored secret in git, on the EC2, or in the S3 object `linx-ux/secrets/HCAPTCHA_SECRET_KEY`.

## Status an agent must keep

Published and testable: ENTERMODA-40109, ENTERMODA-40110, ENTERMODA-44977. ENTERMODA-40108 is only the login POST body. ENTERMODA-40102 is not done until `ValidateToken` refuses an expired password. Test script: `docs/pentest/AWS-Windows-publicado-roteiro-de-testes.md`.
