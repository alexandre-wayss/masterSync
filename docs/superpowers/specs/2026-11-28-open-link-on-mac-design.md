# Abrir no Mac: link do celular abre direto no navegador do Mac

## Intenção

Estou num link no Chrome do Android, toco em Compartilhar → **Abrir no Mac**, e o link abre na hora no navegador padrão do Mac. Sem sair do Chrome, sem o masterSync abrir na frente.

## Objetivos

- Nova opção **"Abrir no Mac"** no Compartilhar do Android (alvo de compartilhamento separado do "masterSync" atual).
- Ao tocar: envia o link, mostra um aviso curto no celular ("Enviado ao Mac" ou o motivo da falha) e fecha, sem mostrar a interface do app.
- No Mac: abre o link no navegador padrão e mostra um aviso flutuante "Link aberto do celular".
- Corrigir o compartilhamento de texto para o "masterSync" normal: hoje o `EXTRA_TEXT` é ignorado em `MainActivity.handle`; o texto/link deve chegar à Conversa.

## Fora do escopo

- Mac → celular (continua indo para a Conversa como hoje).
- Histórico de links abertos.

## Anti-objetivos

- O Mac abrir qualquer coisa que não seja `http`/`https` (nada de `file:`, `javascript:`, esquemas de apps).
- Aceitar o pedido de quem não é o celular pareado.
- O app abrir por cima do Chrome.

## Abordagens consideradas

- **A. Alvo próprio "Abrir no Mac" (escolhida).** Um toque, não tira o usuário do Chrome, e o "masterSync" normal continua servindo para guardar na Conversa.
- **B. Reaproveitar o "masterSync" atual**, abrindo direto quando for link. Mais simples, mas perde a opção de só guardar e abre o app por cima toda vez.

## Como funciona

- **Protocolo:** nova mensagem `openUrl` com `{ "type": "openUrl", "text": "<https://…>" }` (reaproveita o campo `text` que o `Message` já tem), enviada do Android ao Mac pela conexão TLS já pareada. Documentar em `docs/PROTOCOLO.md`.
- **Android:** atividade transparente (sem UI, `Theme.Translucent.NoTitleBar`, `excludeFromRecents`, `taskAffinity` própria) com `intent-filter` `ACTION_SEND` + `text/plain` e rótulo "Abrir no Mac". Extrai a **primeira URL http/https** do `EXTRA_TEXT` (o Chrome manda às vezes "título\nlink"), envia via o cliente já conectado e mostra um `Toast`. Sem Mac conectado ou sem link válido: Toast explicando e nada é enviado. Vale nas duas edições (não pede permissão nova).
- **Mac:** novo `case "openUrl"` no despacho de mensagens do `NexusModel`; valida esquema http/https, host não vazio e tamanho (≤ 2048), abre com `NSWorkspace.shared.open` e mostra o aviso flutuante existente (`actionFeedback`). Link inválido: ignora e mostra "Link recusado".
- **Lógica testável:** extração da URL no Android e validação no Mac ficam em funções puras com testes unitários.

## Deixado para quem implementa

- Nome exato das classes e onde a atividade obtém o cliente conectado.
- Se o Mac precisa anunciar `openUrl` em `capabilities` para o Android esconder a opção em Macs antigos (decisão: não; versões antigas só ignoram a mensagem desconhecida, e o Android mostra "Enviado ao Mac").
