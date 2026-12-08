# Quadro do que foi feito

Build compilado no EC2 `i-0a266494b999c1b81` (sa-east-1) em 1º de dezembro de 2026, 15:01 (Brasília), commit `108f904f`, workflow [46705322511](https://github.com/andrevilmo/linx-ux/actions/runs/46705322511). Os runs seguintes daquele dia só levaram documentos. Não recompilaram Service, Portal nem Application.

Os três sites só respondem no próprio Windows. Não há endereço público.

| Site | Porta | Atalho | Pasta no EC2 |
|---|---|---|---|
| Application | 8174 | 8080 | `C:\Linx Program Files\Linx Framework 6.0.0\Application` |
| Portal | 8172 | 8081 | `...\Portal` |
| Service | 1710 | 8082 | `...\Service` |

O SQL desse host aponta para o QA `10.16.0.4:1433`. As telas abrem mesmo quando essa conexão estoura o tempo. Prova que precisa de usuário, e-mail ou lista de ambientes só fecha se o Service alcançar esse SQL.

## Publicado nesse host

| Item | O que entrou |
|---|---|
| ENTERMODA-40109 | Esqueci a senha: a mesma frase para todo mundo |
| ENTERMODA-40110 | Salto só para o Portal ou para o host da aplicação daquela sessão |
| ENTERMODA-44977 | Foco no campo da senha, expurgo de `TCS_LOG_ACESSO_AUTH`, histórico de senha (`ERRAUT009`, `ERRAUT023`). Não é um dos 13 épicos do pentest 2025 |
| ENTERMODA-40108 | Só a parte do login: `AuthenticateJson` manda a senha no corpo do POST |
| hCaptcha | Widget na segunda tela (senha) quando `HCaptcha.Enabled` é true e a site key está preenchida |
| MFA | TOTP depois da escolha da empresa. O código não fica na tela da senha |
| SSO | Microsoft como primeiro fator, ao lado da senha, para usuário com Utiliza SSO |
| Login | Primeiro o usuário, depois a senha. Senha aleatória na criação. Criar senha escondido. Controles do usuário na horizontal |
| Operador | Scripts que criam e apagam `admin.<login>` no mesmo grupo |
| Amostra | POC .NET 8 de login, SSO e MFA, publicada em `C:\Sample-SSO-MFA` |
| Máquina local | Atalho `xfreerdp3` com teclado ABNT2 para o mesmo Windows |

## Aberto nesse host

| Item | Por que não está fechado |
|---|---|
| ENTERMODA-40108 | Falta a troca de senha, o desktop, `no-referrer` e `no-store` |
| ENTERMODA-40102 | No código desta branch o `ValidateToken` recusa senha vencida com `ERRAUT024`. O host publicado em 1º de dezembro ainda não tem isso. Prova: [ENTERMODA-40102-roteiro.md](ENTERMODA-40102-roteiro.md) |
| ENTERMODA-40103 … 40107 e 40111 … 40114 | Não estão neste build. Deploys antigos de CORS, de headers e de `BlockDangerousInput` foram substituídos por este |
| hCaptcha no servidor | A site key está no git (`fe68f0c8-a790-44ee-bddc-a0d4e1649cfe`). A secret key está vazia no git, no `Web.config` do IIS e no segredo `SI_PDR_HCAPTCHA_SECRET_KEY`. O objeto S3 `s3://omnipos-cicd-253957900820-sa-east-1/linx-ux/secrets/HCAPTCHA_SECRET_KEY` não existe. O login responde `Captcha não configurado no servidor.` |

A frase pública do esqueci a senha, em todos os casos, é: `Se o usuário estiver cadastrado, você receberá um e-mail com o link para redefinir a senha.`

O roteiro passo a passo está em [AWS-Windows-publicado-roteiro-de-testes.md](../pentest/AWS-Windows-publicado-roteiro-de-testes.md).
