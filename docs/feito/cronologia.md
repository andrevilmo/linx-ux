# Ordem do trabalho

A carga deste repositório nesta linha começa em 10 de julho de 2026. Abaixo está o que cada bloco entregou, não a lista de cada commit.

## Julho de 2026 — senha, auditoria, rodapé

- Rodapé deixa de cobrir o menu ao mudar zoom, resolução ou tamanho da janela.
- Fluxo de senha por link de e-mail. Tela de desbloqueio. SMTP Linx. Depois da senha vencida alterada, o retorno é o login.
- Bloqueio em 5 tentativas. Botão de desbloqueio no cadastro de usuário server. Evento de desbloqueio quando a própria pessoa troca a senha.
- Auditoria em `LX_TCS.TCS_LOG_ACESSO_AUTH`.
- Exportação passa a levar o código do grupo econômico.
- Tasks do VS Code e task de pacote de deploy.

## 5 a 11 de agosto — IIS na AWS

- CI novo: GitHub Actions, S3, SSM, MSBuild, três sites (8174, 8172, 1710).
- Ajustes de Build Tools, pacote, `Web.config` do QA, pools isolados, `ShellMode` PROD, ServiceBus local desligado.
- Workspace persistente `C:\lx\si-pdr`.
- SSO Azure AD (MSAL) entra no Portal e é publicado nesse CI. Cliente confidencial na URL de autorização.

## 24 a 28 de agosto — MFA no ar

- Plano do TOTP vira regra de implementação.
- APIs no Service, schema `LX_TCS`, desafio depois da empresa, ticket na Application.
- Utiliza SSO, Utiliza MFA e Revoga MFA nas telas de usuário que já existiam.
- Acentos em UTF-8 com BOM. Ticket expirado pede código novo. Clique no ambiente deixa de voltar em loop ao Portal.
- O IIS para antes do publish e os pools sobem depois.

## Setembro — SSO completo, inscrição, amostra

- Login em duas telas: usuário, depois senha, com Microsoft ao lado quando o usuário pode.
- Vínculo Azure gravado, conta divergente recusada, Revogar SSO, `login_hint`, log do processo.
- Usuário de serviço barrado no Portal e permitido na API.
- QR de inscrição, bloqueio do TOTP, segredo impresso no fluxo de inscrição, janela do código alargada.
- POC desktop .NET 8 e pasta `C:\Sample-SSO-MFA`.
- Guias de usuário, de API, de desktop e o Word/PDF do Portal.
- Pacote `INSTALL_MFA_SSO` (SQL e DLLs relativas ao IIS). Lookup de ambientes do usuário editado restaurado.
- Estória da construção do MFA.

## Outubro — senha no POST, histórico, captcha começa

- `MfaTotpWindowSteps` configurável.
- Casca de senha vencida volta ao login do Portal (ainda não é o ENTERMODA-40102).
- `AuthenticateJson` manda a senha no corpo. Senha aleatória na criação. Criar senha escondido. Usuário server na horizontal.
- ENTERMODA-44977: foco, expurgo do log (várias correções até o carimbo só gravar com a tabela realmente limpa) e histórico de senha.
- Publicações de CI dessa branch no IIS.

## Novembro — hCaptcha e o admin do operador

- hCaptcha na segunda tela, em português, centralizado, com a mensagem de erro no padrão do login.
- Scripts SQL e depois o pacote PowerShell que cria e apaga `admin.<login>` no mesmo grupo, com módulos da empresa e limpeza de cache.

## 1º a 3 de dezembro — épicos de senha no host

- ENTERMODA-40109 e ENTERMODA-40110 publicados no commit `108f904f`.
- Estimativa em horas só dos 13 épicos do pentest que seguem abertos (`docs/pentest/`).
- Roteiro do que está no Windows, com o épico no título de cada prova, e a versão Word.

## 7 e 8 de dezembro — RDP na máquina local

- Pacote Remmina / xfreerdp ABNT2. O caminho que ficou é o `xfreerdp3` com grab, domínio omitido, senha passada direto, sessão que não morre ao voltar o lançador.
- Instruções do agente local. Esta pasta `docs/feito/` guarda o mesmo registro em pasta comum.
