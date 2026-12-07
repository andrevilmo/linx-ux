# Pacote Remmina ABNT2

Arquivos para o **seu Linux** (não use Remmina dentro do navegador/noVNC).

## Download

- `update-remmina-abnt2.sh` — atualiza todos os `~/.local/share/remmina/*.remmina`
- `AWS-Windows-abnt2.remmina` — perfil RDP do host AWS Windows
- `AWS-Windows-xfreerdp.sh` — atalho xfreerdp3/xfreerdp

## Uso

```bash
# 1) Fechar o Remmina
# 2) Atualizar todos os perfis RDP
bash update-remmina-abnt2.sh

# 3) Perfil AWS (opcional)
cp AWS-Windows-abnt2.remmina ~/.local/share/remmina/
# edite usuario/senha no Remmina

# 4) Ou xfreerdp
bash AWS-Windows-xfreerdp.sh
# ou: bash AWS-Windows-xfreerdp.sh 18.231.155.145 administrator
```

Host: `18.231.155.145` (porta 3389).
