# ENTERMODA-40102 — roteiro de teste no AWS Windows

A prova é no Windows do EC2 `i-0a266494b999c1b81`, depois que o CI publicar o commit que contém `Autorizacao.PasswordExpiration`. Abra os sites no próprio Windows. Não há endereço público.

| Site | Endereço |
|---|---|
| Portal | `http://localhost:8172/` |
| Application | `http://localhost:8174/` |
| Service | `http://localhost:1710/` |

A data vencida é a mesma regra da Application: não é autenticação Windows e `DateTime.Now >= DataExpiracaoSenha`. O Service responde `ERRAUT024 - A senha está vencida. Altere a senha para continuar.`

Chamada de negócio passa por `ValidateToken`. `ChangeUserPassword` não passa. `IsPasswordExpired` também não passa: devolve `true` ou `false`.

Se o Service deste host não alcança o SQL do QA (`10.16.0.4:1433`), a prova que grava ou lê usuário não fecha aqui. Aponte para um Service que alcance esse SQL, ou rode no Windows quando a conexão estiver de pé.

## 1. Senha vencida, chamada de negócio falha

1. No SQL, escolha um usuário que não é Windows e ponha `DATA_EXPIRACAO_SENHA` em hoje ou antes.
2. Entre no Portal e abra a Application desse usuário.
3. A janela de troca abre. A casca não fica em branco. Fechar, cancelar ou sair da página volta ao login do Portal.
4. Com o token que o login devolveu, chame um método de negócio que passa por `ValidateToken` (qualquer consulta de cadastro autenticada). A resposta é `ERRAUT024`.
5. Repita a chamada depois de fechar a janela. Continua `ERRAUT024`.

## 2. Troca bem-sucedida libera a chamada

1. Na mesma janela, troque para uma senha nova, fora da atual e do histórico.
2. `ChangeUserPassword` conclui. A data passa para hoje mais os dias de expiração.
3. Entre de novo. A janela de senha vencida não abre.
4. A mesma chamada de negócio do passo 1 responde sem `ERRAUT024`.

## 3. UpdateExpiration não libera antes da hora

1. Com a senha ainda vencida e a sessão da Application aberta na janela, envie POST para `http://localhost:8174/LIA/UpdateExpiration` (o endereço que a própria Application usa).
2. A sessão não perde a marca de expiração. A chamada de negócio segue em `ERRAUT024`.
3. `http://localhost:1710/LinxFrameworkAutorizacao/IsPasswordExpired?userUid=<uid>` devolve `true`.
4. Depois da troca do passo 2, o mesmo `IsPasswordExpired` devolve `false`. Só então um POST de `UpdateExpiration` pode limpar a marca.

## 4. Usuário Windows

1. Usuário com autenticação Windows e `DATA_EXPIRACAO_SENHA` no passado.
2. O login não abre a janela de senha vencida.
3. A chamada de negócio não devolve `ERRAUT024`.

## 5. Troca voluntária pelo menu

1. Usuário com senha ainda válida.
2. Abra a troca pelo menu. A janela abre.
3. Cancele. A janela fecha e o uso continua. Não vai para o login.
4. A chamada de negócio segue sem `ERRAUT024`.

## O que este build não prova

`TcsAutorizacao.AuthorizationServices.Operations.cs` tem a mesma recusa em `ValidateToken`, e esse arquivo não entra no `Linx.Framework.BV.csproj`. O Service publicado é o `AutorizacaoDomainService`. Desktop que chama `LinxFrameworkAutorizacao` fica coberto pelo passo 1. Um executável que valida o token só dentro daquele arquivo antigo não está neste IIS.
