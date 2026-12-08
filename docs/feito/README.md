# O que foi feito

Registro do trabalho desta linha (julho a dezembro de 2026): senha, MFA, SSO, publicação no IIS da AWS, pacote do operador e a máquina Linux que abre o Windows por RDP.

Os textos longos de uso e de API continuam nas pastas de origem. Esta pasta junta o que estava espalhado, inclusive o que só existia em `AGENTS.md` e em `.cursor/`.

| Arquivo | Conteúdo |
|---|---|
| [o-que-foi-feito.md](o-que-foi-feito.md) | Quadro do que está no ar e do que continua aberto |
| [epicos-senha.md](epicos-senha.md) | Esqueci a senha, salto de URL, senha no POST, foco, expurgo e histórico |
| [ENTERMODA-40102.md](ENTERMODA-40102.md) | Senha vencida: o que o Service recusa e o que a janela já fazia |
| [ENTERMODA-40102-roteiro.md](ENTERMODA-40102-roteiro.md) | Prova no AWS Windows |
| [mfa-totp.md](mfa-totp.md) | Desenho do TOTP que foi combinado e implementado |
| [sso-e-login.md](sso-e-login.md) | Microsoft (Azure AD), login em duas telas, cadastro e amostra desktop |
| [aws-iis.md](aws-iis.md) | CI GitHub Actions → EC2 → três sites IIS, e o build publicado |
| [maquina-local.md](maquina-local.md) | RDP ABNT2, recorte de tela e hCaptcha no QA |
| [operador-admin.md](operador-admin.md) | Admin `admin.<login>` no mesmo grupo econômico |
| [cronologia.md](cronologia.md) | Ordem em que o trabalho entrou |

Guias que já existiam e continuam valendo:

- [Roteiro do que está publicado](../pentest/AWS-Windows-publicado-roteiro-de-testes.md)
- [Estória da construção do MFA](../estorias-construcao-mfa.md)
- [API MFA e SSO](../login-mfa-sso-api.md)
- [Desktop .NET](../login-mfa-sso-desktop-dotnet.md)
- [Usuário no Portal](../login-mfa-sso-usuario.md)
- [SSO no Portal](../si-pdr-portal-sso.md)
- [Azure AD / MSAL](../sso-azure-ad-msal-guide.md)
- [IIS na AWS](../si-pdr-aws-iis.md)
- [SQL do MFA/SSO](../../Main/BM/Linx.Framework.Autorizacao.BM/Linx.Framework.Autorizacao.BM/Scripts/APPLY_SSO_MFA.md)

Não há segredo de hCaptcha, senha de RDP nem client secret do Azure nestes arquivos. Esses valores não entram no git.
