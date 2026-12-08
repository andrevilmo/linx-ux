# ENTERMODA-40102 — senha vencida recusada no servidor

A linha de aceite: enquanto a senha está vencida, o servidor recusa o uso. Fechar a janela não devolve o acesso.

O código desta branch faz essa recusa no Service publicado (`AutorizacaoDomainService`). A prova no Windows está em [ENTERMODA-40102-roteiro.md](ENTERMODA-40102-roteiro.md). O épico só fecha depois dessa prova.

A janela da Application já existia e não deixa a casca em branco. Isso sozinho não fecha o épico.

## O que já está no código

A Application marca a sessão e segura a tela. Isso já estava antes desta branch.

| Peça | Onde | O que faz hoje |
|---|---|---|
| Marca a sessão | `LIAController.AuthenticateUser` | `Session["Expiracao"]` fica verdadeiro quando não é Windows e `DateTime.Now >= DataExpiracaoSenha` |
| Segura o shell | `App/main.js`, `viewmodels/shell.js` | Em PROD, com essa marca, não ativa o router. Abre a troca de senha |
| Saída da janela | `modalChangePassword.js` | Cancelar, falhar o logoff suave ou fechar a página manda para `logoff` e daí ao login do Portal |
| Filtro só no navegador | `main.js` `passwordChangeOnlyMode` | Enquanto a flag está na memória, o ajax só deixa `ChangeUserPassword`, `UpdateExpiration` e `LogoffForPasswordChange` |
| Troca que avança a data | `Autorizacao.AuthorizationServices.Operations.ChangeUserPassword` | Depois da troca, `DataExpiracaoSenha` vai para hoje mais os dias de `ResolvePasswordExpirationDays`. O mesmo avanço existe em `TcsAutorizacao.ChangeUserPassword` |
| `ChangeUserPassword` não passa pelo token | `LinxFrameworkAutorizacaoController.ChangeUserPassword` | A ação chama o domínio direto. Não chama `ValidateToken` |

O JavaScript da troca, no sucesso, zera a flag no cliente e vai para o logoff. Não chama `UpdateExpiration`.

## O que o código faz agora

Regra única em `Autorizacao.PasswordExpiration`: não é Windows e `DateTime.Now >= DataExpiracaoSenha`. Mensagem `ERRAUT024 - A senha está vencida. Altere a senha para continuar.`

- `AuthenticateUser` continua devolvendo o login e o token, para a janela abrir.
- `ValidateToken` chama essa regra antes de aceitar o token. Chamada de negócio passa por `LinxBusinessAutorization.ValidateAuthorization`.
- `ChangeUserPassword` não chama `ValidateToken` e continua avançando a data.
- `IsPasswordExpired` responde `true` ou `false` sem passar pelo token.
- `UpdateExpiration` só limpa `Session["Expiracao"]` quando `IsPasswordExpired` devolve `false`. Falha de rede ou de SQL não limpa.
- `TcsAutorizacao.ValidateToken` tem a mesma recusa no fonte. Esse arquivo não está no `Linx.Framework.BV.csproj`, então o IIS desta publicação não o compila. Desktop que usa o Service cai no `ValidateToken` publicado.

## O que ainda falta

A prova no host, no roteiro. Enquanto o IIS publicado for o build de 1º de dezembro, o servidor desse host ainda aceita o token com senha vencida.

`ChangeUserPassword` grava a data nova à meia-noite (`DateTime.Now.Date` mais os dias), então o dia de hoje já conta como vencido. A troca voluntária pelo menu, com senha ainda válida, continua só abrindo e fechando.
