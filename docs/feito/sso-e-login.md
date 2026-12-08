# SSO Microsoft e o login em duas telas

## O que entrou

Azure AD com MSAL no Portal, no padrão do guia OmniPOS. Client, tenant e object id ficam no Portal. O client secret entra no IIS a partir do segredo de CI (`SI_PDR_SSO_CLIENT_SECRET`), lido do S3. O publish não apaga um secret que já está no `Web.config` vivo. Falha ao injetar o secret não derruba a publicação do Portal. O smoke do `SsoLogin` também não falha o deploy quando o secret falta.

As DLLs do MSAL são copiadas para o `bin` do Portal no deploy.

Fluxo que ficou:

1. Primeira tela: usuário e continuar. A senha não aparece.
2. Segunda tela: senha. Se o usuário tem Utiliza SSO e o SSO do Portal está ligado, aparece entrar com Microsoft. A senha continua sendo um primeiro fator válido.
3. O Microsoft recebe `login_hint` com o e-mail do cadastro.
4. O retorno cai em `http://localhost:8172/Account/SsoCallback` e segue como o `NomeAutenticacao` do CONTINUAR.
5. O vínculo Azure é gravado. Conta Microsoft diferente do vínculo é recusada.
6. Cancelar na Microsoft volta ao login com erro, sem abrir a Application.
7. Se o grupo exige MFA, o TOTP do Linx roda depois da empresa. O SSO não dispensa o código.
8. Revogar SSO limpa o vínculo. Se o SQL não abre, a resposta é JSON `SSOF-REV`.
9. O processo inteiro do SSO no Portal é logado em `TCS_LOG_ACESSO_AUTH`.

Utiliza SSO grava no Save das telas de usuário. Revoga SSO aparece no Cadastro e Manutenção de Usuários e na barra, ao lado de Revoga MFA, e só habilita quando a flag está ligada.

Usuário de serviço (`INDICA_USUARIO_SERVICO`) é barrado no Portal e no PortalSSO. API e desktop seguem. A flag é lida pelo Entity Framework no CONTINUAR. `GetPortalLoginOptions` continua funcionando se a coluna de serviço ainda não existe.

Erro real do MSAL é mostrado, em vez de uma mensagem genérica que escondia a causa.

## Onde está o detalhe

| Público | Arquivo |
|---|---|
| Quem usa o Portal | [login-mfa-sso-usuario.md](../login-mfa-sso-usuario.md) e [login-sso-usuario.md](../login-sso-usuario.md) |
| Quem chama a API | [login-mfa-sso-api.md](../login-mfa-sso-api.md) |
| Desktop .NET | [login-mfa-sso-desktop-dotnet.md](../login-mfa-sso-desktop-dotnet.md) |
| Parâmetros do Portal | [si-pdr-portal-sso.md](../si-pdr-portal-sso.md) |
| Passo a passo Azure / MSAL | [sso-azure-ad-msal-guide.md](../sso-azure-ad-msal-guide.md) |

Há também Word e PDF em `docs/`: `Linx-UX-MFA-SSO-Portal.docx`, `Linx-UX-SSO-Portal.docx`, `Linx-UX-Autenticacao-MFA-SSO-API.pdf`.

## Cadastro de usuário

Na criação não há campos para digitar senha. Com e-mail válido, o Service manda uma senha aleatória. A tela não mostra essa senha. A opção de criar senha na hora ficou escondida.

Na manutenção, os controles de servidor ficam na horizontal, inclusive Revoga MFA e Revoga SSO quando a empresa usa essas opções. Editar um usuário que já existe continua mostrando a lista de ambientes (lookup de ambientes e `IdLinx` restaurados depois do pacote `INSTALL_MFA_SSO`).

## Amostra desktop

`samples/LinxUxAuthDesktopPoc` é um POC .NET 8 que fala com o Service: login, SSO e MFA. O CI publica o binário win-x64 e os documentos em `C:\Sample-SSO-MFA` no Windows da AWS. `--list` imprime os ambientes de `PortalUserAccess`.
