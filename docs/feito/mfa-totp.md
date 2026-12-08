# MFA TOTP — o que foi combinado e construído

Google Authenticator e Microsoft Authenticator. O Linx não entrega um aplicativo autenticador.

SSO (Azure AD) é só o primeiro fator. Se o grupo escolhido tem MFA ligado, o TOTP do Linx ainda roda. O MFA da Microsoft não substitui o nosso.

Primeira entrega: Portal e Application. PDV / `loginPOS` / `LJV_VENDEDOR` ficou com schema e API. A tela não foi ligada.

As tabelas são SQL manual, no mesmo padrão de `TCS_LOG_ACESSO_AUTH`. Não saíram de BMD nem de tela de cadastro gerada.

O segredo é cifrado com `Linx.Security.Cryptography` (`UseSeed = false`). `ACCESS_SECRET` nunca é logado em claro.

A estória de produto está em [estorias-construcao-mfa.md](../estorias-construcao-mfa.md). O SQL está em [APPLY_SSO_MFA.md](../../Main/BM/Linx.Framework.Autorizacao.BM/Linx.Framework.Autorizacao.BM/Scripts/APPLY_SSO_MFA.md).

## Origem (`tableOrigin`)

Toda API de MFA e de dispositivo confiável recebe `tableOrigin`. O código da API fica em `TABLE_ORIGIN`. O nome físico da tabela não sai para quem chama.

| `tableOrigin` | Significado | `idUserMfa` |
|---|---|---|
| `UX` | Portal / Application | `TCS_USUARIO_AUTENTICACAO.ID_USUARIO` |
| `PDV` | Vendedor do PDV | `LJV_VENDEDOR.ID_VENDEDOR` |
| `CLIENTE_CONNECT` | Cliente Connect | id que o chamador manda |

Apelidos antigos, só no código: `TCS_USUARIO_AUTENTICACAO` → `UX`, `LJV_VENDEDOR` → `PDV`.

## Tabelas

### `LX_TCS.TCS_GPECON_MFA` — política da empresa

Sem linha para o grupo, o MFA está ligado (opt-out). Linha com `INDICA_MFA_HABILITADO = 0` desliga a empresa e os usuários dela. Empresa desligada ganha do Utiliza MFA do usuário.

A política entra pela API (`GetMfaCompanyPolicy` / `SetMfaCompanyPolicy`). Não há tela própria de empresa.

| Coluna | Significado |
|---|---|
| `ID_GPCON` (PK) | O mesmo `IdLinxGpecon` do Portal / `TCS_EMPRESA_AUTENTICACAO.ID_LINX` |
| `INDICA_MFA_HABILITADO` | MFA da empresa ligado ou desligado |
| `INDICA_DISPOSITIVO_CONFIAVEL` | Lembrar dispositivo. Fica no banco. A tela desta entrega esconde |
| `QTD_DIAS_CONFIANCA` | Dias. Padrão 0, sempre pede |

O interruptor é por grupo, não por `TCS_AMBIENTE`. Dois ambientes do mesmo grupo compartilham a política e o segredo TOTP daquele usuário e daquela origem.

### `LX_TCS.TCS_USUARIO_MFA` — cadastro no autenticador

Chave: `(TABLE_ORIGIN, ID_GPCON, ID_USER_MFA)`.

| Coluna | Significado |
|---|---|
| `TABLE_ORIGIN` | `UX` / `PDV` / `CLIENTE_CONNECT` |
| `ID_GPCON` | Empresa |
| `ID_USER_MFA` | Usuário daquela origem. Origens não se misturam |
| `ATIVO` | Inscrito e QR confirmado com o primeiro código de 6 dígitos |
| `ACCESS_SECRET` | Segredo TOTP cifrado |
| `QTD_TENTATIVAS_TOTP` / `DATA_BLOQUEIO_ATE` | Bloqueio do TOTP: 5 erros, 15 minutos |

Um autenticador por usuário, por grupo e por origem. Quem tem vários grupos se inscreve de novo em cada um.

Revogar apaga `ACCESS_SECRET` e põe `ATIVO = 0`. O próximo acesso inscreve de novo. Revogar não é “desligar o MFA com a empresa ainda ligada”.

### Flags em `TCS_USUARIO_AUTENTICACAO`

| Coluna | Padrão | Significado |
|---|---|---|
| `INDICA_UTILIZA_SSO` | `0` | Utiliza SSO |
| `INDICA_UTILIZA_MFA` | `NULL` = ligado | Utiliza MFA |

### `LX_TCS.TCS_USUARIO_MFA_DISPOSITIVO`

As APIs `LinkMfaDevice` e `CheckMfaDevice` existem. A caixa de lembrar dispositivo não aparece. Padrão desligado, 0 dias.

Tabelas novas têm `CREATED_AT` e `UPDATED_AT`.

## Quando o MFA não roda (`UX`)

- `INDICA_USUARIO_SERVICO` verdadeiro. Esse usuário é recusado no Portal e no PortalSSO. API, desktop e Service continuam permitidos.
- `AUTENTICACAO_WINDOWS` verdadeiro.
- Existe linha da empresa com `INDICA_MFA_HABILITADO = 0`.
- Utiliza MFA do usuário é falso. `NULL` ou vazio significa ligado.

Não pula por causa de MFA da Azure nem de SSO. Depois da empresa, o TOTP roda se o MFA da empresa está ligado.

Suporte / personificação: o desafio é o MFA do usuário personificado, no grupo escolhido.

## Ordem do login

O MFA não fica na tela de senha nem na do SSO. Roda depois da escolha do ambiente, quando o `ID_GPCON` já é conhecido. `idGpecon` é o `IdLinxGpecon` do ambiente (`TCS_USUARIO_AUTENTICACAO.ID_LINX_GPECON` / `TCS_EMPRESA_AUTENTICACAO.ID_LINX`).

1. O Portal pede o usuário e continuar, depois a senha. Se o usuário tem Utiliza SSO e o SSO do Portal está ligado, a segunda tela também mostra entrar com Microsoft. A senha continua válida como primeiro fator.
2. `HomeController` / `PortalUserAccess` lista os ambientes. Uma empresa padrão ainda se seleciona sozinha, mas não abre a Application antes do MFA terminar ou ser dispensado pela regra.
3. Aplica as regras de pular para aquele grupo e aquele usuário.
4. Sem segredo ativo, inscreve: grava `TCS_USUARIO_MFA`, mostra o QR (`otpauth://totp/`, emissor = nome da empresa + `NOME_AUTENTICACAO`), a pessoa confirma os 6 dígitos, aí `ATIVO = 1`.
5. Já inscrito: 6 dígitos, TOTP RFC 6238, passo de 30 segundos. A janela é `MfaTotpWindowSteps` no Service (padrão 2, cerca de 90 segundos; o plano original era ±1).
6. O Service devolve um ticket curto daquele usuário, grupo e origem.
7. O Portal põe `mfaTicket` na URL da Application. `LIAController.Authentication` exige o ticket, ou um pulo documentado (casca DEV/SETUP, ou ticket de regra de pulo). Query string sem ticket válido é recusada, salvo regra de pulo.

O bloqueio do TOTP é separado da janela deslizante da senha. Os eventos de MFA entram em `TCS_LOG_ACESSO_AUTH` com `INDICA_CONTA_TENTATIVA = 0`.

Ticket expirado pede o código de novo: `O ticket MFA expirou. Informe o código de 6 dígitos do autenticador novamente.`

## Onde cada parte mora

Service (`LinxFrameworkAutorizacao`), fonte da verdade:

- `GetMfaStatus`, `BeginMfaEnrollment`, `ConfirmMfaEnrollment`, `ValidateMfaCode`, `RevokeMfaSecret`
- `GetMfaCompanyPolicy` / `SetMfaCompanyPolicy`
- `SetUserMfaFlags`
- `LinkMfaDevice` / `CheckMfaDevice`
- `ValidateMfaTicket` / `IssueMfaSkipTicket`

Portal: `MfaController` depois da empresa. A escolha fica pendente até o TOTP passar.

Application: o portão do ticket em `Authentication`. `loginPOS` não entra nesta entrega.

Telas de usuário que já existiam, sem janela nova:

- Cadastro e manutenção de usuários (`CadastroUsuarioLocal`)
- Usuário (Server) (`CadastroUsuarioAutenticacao`)

Controles: Utiliza SSO, Utiliza MFA, Revoga MFA (só habilita se existe `ACCESS_SECRET` válido). Revoga SSO aparece ao lado. Os dois só habilitam quando a flag Utiliza correspondente está ligada.

Auditoria: início da inscrição, confirmação, TOTP certo, TOTP errado, revogação, troca da empresa, dispositivo confiável. `CANAL`: `Portal`, `PortalSSO`, `Application`, `MFA`, `MFA-Admin`. Tipos `M` / `E` / `R` ficam fora da janela de bloqueio da senha.

## Texto no IIS

Arquivos novos de MFA (`.cs` e `.cshtml`) vão em UTF-8 com BOM. No IIS da AWS, `csc` e Razor leem Windows-1252: UTF-8 sem BOM transforma `código` em `cÃ³digo`.

Se o arquivo já está em Windows-1252, converte para UTF-8 e só então põe o BOM. Não se cola um BOM de UTF-8 em bytes 1252.

`Web.config` do Portal e da Application tem `<globalization fileEncoding="utf-8" ... />`. O Service não recebe `fileEncoding` (fontes antigas em 1252).

## Fora desta entrega

- POS / `AppLogin/loginPOS` / ligar `PDV` na tela do Portal ou da Application
- Entidade BMD, cadastro padrão, página administrativa só de MFA
- Caixa de lembrar dispositivo no desafio
- Pular o nosso TOTP porque a Azure já fez MFA
