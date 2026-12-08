# Senha: o que entrou e o que falta

## ENTERMODA-40109 — esqueci a senha, uma frase

Publicado. A resposta não muda se o usuário existe, é autenticação Windows, o e-mail é inválido ou o envio falha. Não volta `ERRAUT005` nem `ERRAUT013`.

- Service, sem login: `RecoverUserPassword` e `SendPasswordResetLink` devolvem HTTP 200 e só a frase, para usuário inexistente, existente, Windows e sem e-mail válido.
- Portal: usuário em branco pede `Informe o usuário.` Os outros casos mostram só a frase. O JSON do `SendPasswordResetLink` traz `success: true` e a mesma frase, também quando o Service falha.
- Application, `ForgotPassword`: usuário em branco devolve `success: false` e `Informe o usuário.` Usuário inexistente e usuário existente devolvem `success: true` e a frase.

Antes deste épico o fluxo de senha por link de e-mail, o desbloqueio depois da troca e o SMTP Linx já tinham sido ajustados (julho de 2026). O link de redefinição ficou em 5 minutos.

## ENTERMODA-40110 — salto só para página nossa

Publicado. Destino recusado volta para `Home/Index?showEnvironments=true` com `Destino não permitido.`

Aceito: o próprio Portal, um caminho que começa com `/`, ou o host da aplicação daquele usuário e daquela sessão. Recusado: `https://evil.example/`, `//evil.example`, `http://usuario@evil.example/` e `javascript:alert(1)`. Sem login, `Home/Redirect` vai para `Account/Login`.

## ENTERMODA-40108 — senha fora do endereço

Parcial, publicado só no login. `AuthenticateJson` recebe a senha no corpo do POST, não na query string. A primeira tela pede o usuário. A segunda pede a senha. Senha errada permanece na tela de senha.

Ainda aberto: troca de senha, canal desktop, `no-referrer` e `no-store`.

## ENTERMODA-44977 — foco, expurgo e histórico

Publicado. Não faz parte dos 13 épicos do pentest 2025.

- O cursor já está no campo da senha na segunda tela.
- Trocar para a senha atual recusa com `ERRAUT009 - A senha deve ser diferente da atual.`
- Trocar para uma das últimas 5 (ou o valor de `Password.HistoryCount`) recusa com `ERRAUT023 - A senha não pode ser igual a uma das senhas utilizadas recentemente.`
- O expurgo de `TCS_LOG_ACESSO_AUTH` roda no login bem-sucedido. O carimbo só grava depois que a limpeza esvaziou o que devia sair (`after=0`). Tabelas de expurgo e de histórico são criadas em qualquer ensure de autenticação. O DELETE passa pelo `DbContext`.

## ENTERMODA-40102 — senha vencida

Não está feito. O que está no ar é só a janela da Application voltar ao login do Portal, em vez de uma casca em branco. Apagar a janela e continuar usando o sistema ainda vale.

O que falta, na ordem combinada:

1. Uma regra no Service: vencida significa `DataExpiracaoSenha` hoje ou antes, e o usuário não é autenticação Windows.
2. `AuthenticateUser` ainda pode devolver os dados do login para a janela de troca abrir, mas o token fica limitado à troca de senha.
3. `ValidateToken` recusa qualquer outra operação. `ChangeUserPassword` continua permitido e já empurra `DataExpiracaoSenha` para a frente.
4. `UpdateExpiration` na Application não limpa `Session["Expiracao"]` até o Service confirmar a data nova.
5. A mesma recusa no token desktop `TcsAutorizacao`, se esse canal usa a mesma senha.
6. Prova: chamada de negócio com o token vencido falha; depois da troca bem-sucedida funciona; usuário Windows não muda; a troca voluntária pelo menu ainda abre e fecha.

## Bloqueio e auditoria (antes dos épicos)

- Cinco tentativas bloqueiam a senha. O cadastro de usuário server já tem botão de desbloqueio.
- A auditoria grava em `LX_TCS.TCS_LOG_ACESSO_AUTH`.
- Troca de senha pelo próprio usuário gera evento de desbloqueio.
- Exportação passou a incluir o código do grupo econômico.
