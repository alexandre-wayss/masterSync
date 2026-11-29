# Instalar e atualizar o app Android completo pelo Mac

**Por quê:** o Play Protect bloqueia a instalação da edição Completa (SMS e acesso às notificações) pelo navegador, sem opção de continuar. Instalação pelo adb não é bloqueada, e todo usuário do masterSync tem o Mac.

**O que faz:** na tela Dispositivos, um cartão "App do celular" com o botão "Instalar ou atualizar o app completo". O Mac baixa da Release mais recente o `MasterSync-Android-Completo.apk` (ou o `-debug`, enquanto não houver release assinada), confere o hash no `SHA256SUMS.txt` da mesma Release e instala com `adb install -r` no celular conectado pelo cabo (ou pelo adb sem fio já configurado).

**Casos:**
- Assinatura diferente da do app instalado: pergunta antes de substituir, avisando que apaga os dados do app no celular.
- App Direto instalado: oferece removê-lo depois.
- Sem celular no adb, hash diferente, download falhou ou instalação recusada: mensagem clara, nada é instalado.

**Depende de:** chave de assinatura fixa no GitHub (cadastrada em 29/11/2026), para que as versões seguintes atualizem por cima.

**Fora do escopo:** atualização automática sem clique; instalar a edição Direta pelo Mac.
