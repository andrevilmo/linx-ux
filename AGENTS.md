# Agent instructions

## SI-PDR / Linx UX (Windows IIS)

This repository’s runtime stack is three IIS applications under Linx Framework 6.0.0:

| Site | Port (AWS CI) | Also | Content root on the EC2 |
|------|----------------|------|-------------------------|
| Application | 8174 | 8080 | `C:\Linx Program Files\Linx Framework 6.0.0\Application` |
| Portal | 8172 | 8081 | `...\Portal` |
| Service | 1710 | 8082 | `...\Service` |

Source lives under `Main\`. Publish/deploy scripts are in `.vscode/` (`stack-to-publish.ps1`, `deploy-to-linx-framework.ps1`).

Linux agents cannot MSBuild this .NET Framework 4.6.1 stack. Build and IIS checks run on the AWS Windows host. A local Linux machine can drive that host over RDP. See [Máquina local como agente](#máquina-local-como-agente).

### AWS CI/CD

Branch **`SI-PDR-CICD-AWS`** adds GitHub Actions → EC2 SSM → IIS deploy.

- Guide: [docs/si-pdr-aws-iis.md](docs/si-pdr-aws-iis.md)
- Workflow: `.github/workflows/si-pdr-aws-iis.yml`
- Scripts: `infra/si-pdr-cicd/scripts/`
- Instance: `i-0a266494b999c1b81` (`EC2AMAZ-H93NPNO`, `sa-east-1`, RDP `18.231.155.145`)
- Persistent workspace: `C:\lx\si-pdr`
- Desktop POC drop: `C:\Sample-SSO-MFA`

Required GitHub secrets: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`.

SSM from a machine that already has those AWS keys:

```bash
aws ssm send-command --region sa-east-1 \
  --instance-ids i-0a266494b999c1b81 \
  --document-name AWS-RunPowerShellScript \
  --parameters commands='["hostname"]'
```

### Rules already in the repo

- MFA / TOTP / SSO login order: [.cursor/rules/mfa-totp-framework-ux.mdc](.cursor/rules/mfa-totp-framework-ux.mdc)
- Local Linux agent, RDP, screenshot, captcha, epic status: [.cursor/rules/agente-maquina-local.mdc](.cursor/rules/agente-maquina-local.mdc)
- Skill with the same operating steps: [.cursor/skills/maquina-local-aws/SKILL.md](.cursor/skills/maquina-local-aws/SKILL.md)

## O que já está implementado

The same record, in a normal folder, is [docs/feito/README.md](docs/feito/README.md): what shipped, what is still open, MFA, SSO, IIS, the local RDP machine, the operator package, and the chronology. Secrets stay out of that folder.

Published build on the AWS host: commit `108f904f`, workflow [46705322511](https://github.com/andrevilmo/linx-ux/actions/runs/46705322511), compiled 1 Dec 2026 15:01 America/Sao_Paulo. Later runs that day only shipped documents. Test script: [docs/pentest/AWS-Windows-publicado-roteiro-de-testes.md](docs/pentest/AWS-Windows-publicado-roteiro-de-testes.md).

| Item | State on that host |
|------|--------------------|
| ENTERMODA-40109 | Esqueci a senha: one public sentence for every user. Published. |
| ENTERMODA-40110 | Redirect only to the Portal or to that session’s application host. Published. |
| ENTERMODA-44977 | Password focus, access-log purge, password history (`ERRAUT009`, `ERRAUT023`). Published. Not one of the 13 pentest epics. |
| ENTERMODA-40108 | Partial. `AuthenticateJson` sends the password in the POST body. Change-password, desktop, `no-referrer`, and `no-store` are still open. |
| ENTERMODA-40102 | In source on this branch, not proved on the host yet. `ValidateToken` rejects an expired non-Windows password with `ERRAUT024`. `ChangeUserPassword` stays allowed. `UpdateExpiration` clears the session only after `IsPasswordExpired` returns false. Plan and test script: [docs/feito/ENTERMODA-40102.md](docs/feito/ENTERMODA-40102.md), [docs/feito/ENTERMODA-40102-roteiro.md](docs/feito/ENTERMODA-40102-roteiro.md). |
| ENTERMODA-40103 … 40107, 40111 … 40114 | Not in this build. |
| hCaptcha | Widget on the password step when `HCaptcha.Enabled` is true and `HCaptcha.SiteKey` is set. Site key in git: `fe68f0c8-a790-44ee-bddc-a0d4e1649cfe`. `HCaptcha.SecretKey` is empty in git, in the IIS `Web.config` on the EC2, and in `SI_PDR_HCAPTCHA_SECRET_KEY`. S3 object `s3://omnipos-cicd-253957900820-sa-east-1/linx-ux/secrets/HCAPTCHA_SECRET_KEY` is missing. Login then returns `Captcha não configurado no servidor.` |
| MFA + SSO | In this build. MFA runs after company selection, not on the password screen. Follow the MFA rule. |
| Local RDP launcher | `pacotes/remmina-abnt2/`. Use `xfreerdp3`, not Remmina, for ABNT2 (`Shift+2` = `@`) and Ctrl. |

### ENTERMODA-40102 — what remains

The acceptance line is unchanged: the server refuses use while the password is expired, and dismissing the dialog does not restore access. Source for that refusal is on this branch. The host is not proved until [docs/feito/ENTERMODA-40102-roteiro.md](docs/feito/ENTERMODA-40102-roteiro.md) passes after the IIS publish.

`PasswordExpiration.IsExpired` matches the Application (`DateTime.Now >= DataExpiracaoSenha`, and not Windows). `ValidateToken` throws `ERRAUT024` before it accepts the token. `AuthenticateUser` still returns login info and a token so the dialog can open. `ChangeUserPassword` does not call `ValidateToken`. `UpdateExpiration` clears `Session["Expiracao"]` only when `IsPasswordExpired` is false.

`TcsAutorizacao.ValidateToken` has the same check in source. That file is not in `Linx.Framework.BV.csproj`, so this IIS build does not compile it. Desktop clients of `LinxFrameworkAutorizacao` use the published `ValidateToken`.

## Máquina local como agente

Use this when the agent runs on the developer’s Linux desktop (the Debian/Ubuntu machine with Wayland or XFCE) and must reach AWS Windows.

### RDP

Package: `pacotes/remmina-abnt2/`. Install on the local machine:

```bash
bash pacotes/remmina-abnt2/install-aws-windows-icon.sh
```

That copies `aws-windows-rdp` to `~/.local/bin/` and writes `~/.config/aws-windows-rdp.env`. The default user is `administrator`. The domain must stay unset: an empty `/d:` makes FreeRDP ask for domain and password. Do not use `/args-from:file:` — older clients treat that prefix as a literal path. The password default lives in `pacotes/remmina-abnt2/aws-windows-rdp` and can be overridden with `AWS_WINDOWS_PASSWORD` or the env file.

Keyboard: `/kbd:layout:0x00010416` (Portuguese ABNT2) plus `+grab-keyboard`. Remmina does not send that grab, so `Shift+2` yields `2` and Ctrl stays on Linux.

Leave fullscreen: Right Ctrl (releases the grab), then Ctrl+Alt+Enter.

The desktop file must keep `StartupNotify=false`. The script detaches with `setsid` so the panel does not kill the session when the launcher returns. Log: `~/.cache/aws-windows-rdp.log`.

If `xfreerdp3` is missing: `sudo apt install -y freerdp3-x11`.

### Screenshot on the local machine

`xfce4-screenshooter -r` fails on Wayland with `o modo selecionado não é suportado no Wayland`. `xclip` does not feed the Wayland clipboard.

On Wayland, capture through the desktop portal and copy with `wl-copy`. Install `python3-dbus`, `python3-gi`, `wl-clipboard`, `xdg-desktop-portal`, and the matching backend (`xdg-desktop-portal-gnome`, `-kde`, or `-gtk`). The steps are in the skill.

On X11 XFCE, region-to-clipboard is:

```bash
xfce4-screenshooter -r -s /tmp/recorte.png && xclip -selection clipboard -t image/png -i /tmp/recorte.png
```

Paste into an app that accepts images.

### hCaptcha on QA 3.11

Copying the AWS publish to `https://qa-ux.linx.com.br/3.11-NT/` copies an empty secret. In the Portal `Web.config` `<PortalSettings>`:

```xml
<add key="HCaptcha.Enabled" value="true" />
<add key="HCaptcha.SiteKey" value="fe68f0c8-a790-44ee-bddc-a0d4e1649cfe" />
<add key="HCaptcha.SecretKey" value="SECRET_DO_MESMO_SITE" />
```

The secret is the hCaptcha secret of site key `fe68f0c8-a790-44ee-bddc-a0d4e1649cfe`. It is not in git and it is not on the EC2. A secret from another hCaptcha site fails verification. To test without captcha, set `HCaptcha.Enabled` to `false`.

### What the local agent must not assume

- Do not treat the password-expired modal as ENTERMODA-40102 done.
- Do not put `HCaptcha.SecretKey` or the RDP password into git. The launcher default is already in the package; new copies stay in `~/.config/aws-windows-rdp.env`.
- SQL on the published host points at QA `10.16.0.4:1433`. Screens respond even when that connection times out. Flows that need a real user, e-mail, or environment list need a Service that reaches that SQL.
