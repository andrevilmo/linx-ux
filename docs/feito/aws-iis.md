# Publicação IIS na AWS

O guia operacional continua em [si-pdr-aws-iis.md](../si-pdr-aws-iis.md). Aqui fica o que foi construído.

## Caminho

GitHub Actions empacota o fonte, sobe para o S3 e manda o SSM no Windows. O host compila com MSBuild e publica nos três sites do Linx Framework 6.0.0.

| Peça | Onde |
|---|---|
| Workflow | `.github/workflows/si-pdr-aws-iis.yml` |
| Scripts | `infra/si-pdr-cicd/scripts/` |
| Publish local (o CI segue o mesmo recorte) | `.vscode/stack-to-publish.ps1`, `.vscode/deploy-to-linx-framework.ps1` |
| Branch de CI | `SI-PDR-CICD-AWS` |
| Instância | `i-0a266494b999c1b81` (`EC2AMAZ-H93NPNO`, `t3.small`, 100 GiB, `sa-east-1`) |
| RDP | `18.231.155.145`, usuário `administrator`, sem domínio |
| Bucket | `omnipos-cicd-253957900820-sa-east-1`, prefixo `linx-ux/runs/` |
| Workspace que permanece | `C:\lx\si-pdr` (robocopy preserva `**/obj`) |
| Trava com o CI do OmniPOS | `C:\lx\.ci-lock` |
| POC na área de trabalho | `C:\Sample-SSO-MFA` |

Segredos do GitHub exigidos no repositório: `AWS_ACCESS_KEY_ID` e `AWS_SECRET_ACCESS_KEY`. Sem eles o workflow não fala com S3 nem com SSM.

Linux não compila esta árvore (.NET Framework 4.6.1). O build roda no Windows.

## O que o pipeline passou a fazer

- Achar o MSBuild do VS 2022 Build Tools, instalar o targeting pack 4.6.1 e o WebBuildTools.
- Empacotar menor, transferir com `tar.gz` e `curl.exe`, semear `Main/Binary` e `AssemblyInfoShared.cs`.
- Publicar Application em Release \| Any CPU para não puxar o WinHost.
- Parar o IIS antes do publish, subir os application pools depois, e guardar o log de erro do MSBuild daquela execução.
- Aplicar os `Web.config` do QA (portas 8174, 8172 e 1710, também 8080, 8081 e 8082). `ShellMode` PROD para os cartões de módulo mostrarem o nome do banco. ServiceBus local de DEV desligado, para o módulo usar o usuário do Portal.
- Manter a connection string de QA no Service. Timeout e comentário ambíguo dessa connection string foram limpos.
- Pular o MSBuild quando a mudança é só view Razor.
- Injetar o client secret do SSO e copiar as DLLs do MSAL. Não falhar o deploy se a pasta `C:\Sample-SSO-MFA` estiver travada, se a injeção do secret falhar, ou se o smoke do `SsoLogin` falhar.
- Um cancelamento de pull request não cancela o deploy de push.

Build de referência no host: commit `108f904f`, 1º de dezembro de 2026, 15:01 (Brasília), workflow 46705322511. Commits de RDP e de documentação depois dessa data não foram recompilados nesse IIS.

## Conferir o host a partir de uma máquina que já tem as chaves AWS

```bash
aws ssm send-command --region sa-east-1 \
  --instance-ids i-0a266494b999c1b81 \
  --document-name AWS-RunPowerShellScript \
  --parameters commands='["hostname"]'
```

No desktop do Windows, não pela internet:

- Portal `http://localhost:8172/`
- Application `http://localhost:8174/`
- Service `http://localhost:1710/`
