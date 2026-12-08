# Administrador do mesmo grupo

Pacote em `pacotes/operador-admin-mesmo-gpecon/`. O manual de quem executa é o `LEIA-ME.md` dessa pasta. Há um zip publicado do mesmo pacote.

Dois scripts falam com o Service. Um cria um login de administrador ao lado de uma pessoa que já existe. O outro apaga só esse administrador. Sem `-Confirmar` os dois só simulam.

- Login alvo: a pessoa que já entra. A senha dela não muda e ela não é apagada.
- Login admin: sempre `admin.` mais o login alvo. Exemplo: alvo `teste.franqueado`, admin `admin.teste.franqueado`.
- O admin nasce no mesmo grupo econômico do alvo, administrador nos mesmos ambientes.
- O script liga os módulos da empresa, grava acesso total aos módulos que a tela daquele ambiente lista e limpa o cache de módulos do Service. Sem a limpeza a tela abre cinza, sem cartões.
- Se o admin já existe, o script não cria outro. Só completa regra de módulo que falta.
- O envio dos módulos inclui `CnpjCpf`.
- Apagar remove regras, a cópia do usuário em cada aplicação, os acessos, o log daquele login e o próprio login. Não apaga módulos da empresa nem o login alvo. Nome que não começa com `admin.` é recusado.

No QA `3.11-NT` a tela é `https://qa-ux-app.linx.com.br/3.11-NT/` e o Service é `https://qa-ux-svc.linx.com.br/3.11-NT`. No Windows publicado da AWS o padrão `http://127.0.0.1:1710` grava naquele host, não no QA. Se esse Service não alcança o SQL, o script falha na gravação. Aponte `-ServiceUrl` para um Service que alcance o QA.

Os scripts SQL anteriores (criar, reverter, apontar para `qa-ux-portal-3-12-RT`, senha fixa, contar acessos, liberar módulos do catálogo) foram o caminho de banco. O pacote que ficou para o operador é o par de scripts do Service.
