---
name: masterSync · site
description: A landing page em que a rolagem é a transferência; um único fio de dados liga o celular ao Mac e termina nos dois downloads.
colors:
  grafite-fundo: "#0E1013"
  grafite-superficie: "#14171B"
  grafite-elevado: "#1B1F24"
  borda: "rgba(255,255,255,.09)"
  fio-de-cabelo: "rgba(255,255,255,.07)"
  tinta: "#EDEFF1"
  tinta-media: "#A1A6AE"
  tinta-tenue: "#868C95"
  verde-agua: "#5ED8A9"
  verde-preenchimento: "#0BC18D"
  verde-preenchimento-hover: "#10CC96"
  tinta-sobre-verde: "#06130D"
  alerta: "#E5675C"
  cifra: "#3E8F72"
  tela-android: "#161820"
  cartao-android: "#1F2129"
  papel-fundo: "#F2F4F7"
  papel-superficie: "#FFFFFF"
  papel-elevado: "#E8ECF0"
  borda-clara: "rgba(20,24,32,.10)"
  fio-de-cabelo-claro: "rgba(20,24,32,.09)"
  tinta-clara: "#14161B"
  tinta-media-clara: "#4F545C"
  tinta-tenue-clara: "#5E636B"
  verde-agua-claro: "#007950"
  fio-claro: "#0A9E72"
  alerta-claro: "#C8473C"
  cifra-clara: "#2F7D61"
  tela-android-clara: "#F4F6F9"
typography:
  display:
    fontFamily: "Funnel Display, system-ui, sans-serif"
    fontSize: "76px"
    fontWeight: 600
    lineHeight: 0.96
    letterSpacing: "-0.04em"
  headline:
    fontFamily: "Funnel Display, system-ui, sans-serif"
    fontSize: "64px"
    fontWeight: 600
    lineHeight: 1
    letterSpacing: "-0.04em"
  hour:
    fontFamily: "Funnel Display, system-ui, sans-serif"
    fontSize: "96px"
    fontWeight: 200
    lineHeight: 0.82
    letterSpacing: "-0.04em"
    fontFeature: "tnum"
  title:
    fontFamily: "Funnel Display, system-ui, sans-serif"
    fontSize: "38px"
    fontWeight: 600
    lineHeight: 1.04
    letterSpacing: "-0.03em"
  title-sm:
    fontFamily: "Funnel Display, system-ui, sans-serif"
    fontSize: "18px"
    fontWeight: 600
  lede:
    fontFamily: "Funnel Sans, system-ui, sans-serif"
    fontSize: "18.5px"
    fontWeight: 400
    lineHeight: 1.55
  body:
    fontFamily: "Funnel Sans, system-ui, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.5
  caption:
    fontFamily: "Funnel Sans, system-ui, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.55
  data:
    fontFamily: "Geist Mono, ui-monospace, SF Mono, Menlo, monospace"
    fontSize: "12.5px"
    fontWeight: 500
rounded:
  alvo: "12px"
  pacote: "14px"
  painel: "16px"
  captura: "18px"
  aviso: "20px"
  pilula: "999px"
spacing:
  calha: "56px"
  margem-secao: "120px"
  coluna-gap: "64px"
  gap-cartoes: "32px"
  gap-botoes: "12px"
components:
  button-primary:
    backgroundColor: "{colors.verde-preenchimento}"
    textColor: "{colors.tinta-sobre-verde}"
    typography: "{typography.body}"
    rounded: "{rounded.pilula}"
    padding: "0 22px"
    height: "50px"
  button-primary-hover:
    backgroundColor: "{colors.verde-preenchimento-hover}"
  button-ghost:
    textColor: "{colors.tinta}"
    rounded: "{rounded.pilula}"
    padding: "0 22px"
    height: "50px"
  button-small:
    backgroundColor: "{colors.verde-preenchimento}"
    textColor: "{colors.tinta-sobre-verde}"
    rounded: "{rounded.pilula}"
    padding: "0 18px"
    height: "40px"
  segmented-option:
    textColor: "{colors.tinta-media}"
    rounded: "{rounded.pilula}"
    padding: "0 16px 0 12px"
    height: "38px"
  segmented-option-active:
    backgroundColor: "{colors.tinta}"
    textColor: "{colors.grafite-fundo}"
  packet-chip:
    backgroundColor: "{colors.grafite-superficie}"
    textColor: "{colors.tinta}"
    rounded: "{rounded.pacote}"
    padding: "7px 14px 7px 7px"
  pairing-chip:
    backgroundColor: "{colors.grafite-elevado}"
    textColor: "{colors.tinta}"
    rounded: "{rounded.pilula}"
    padding: "6px 12px"
  media-frame:
    backgroundColor: "{colors.grafite-superficie}"
    rounded: "{rounded.captura}"
  code-notice:
    backgroundColor: "{colors.grafite-elevado}"
    textColor: "{colors.tinta}"
    rounded: "{rounded.aviso}"
    padding: "18px 20px"
    width: "330px"
---

# Design System: masterSync · site

Este arquivo descreve só a landing page em `site/`. O sistema visual dos apps nativos (macOS e Android) está em `docs/DESIGN.md` e não é regido por este documento. Os valores aqui vêm do que está publicado em `site/css/style.css`, `site/js/fio.js` e `site/js/glyph.js`.

## Overview

**Creative North Star: "O fio"**

A rolagem do visitante é a transferência. Um único fio de dados verde-água atravessa a página inteira: sai da linha da notificação no Android, entra no elemento real do Mac, percorre um dia de uso, passa pela planta da casa sem sair pelas paredes e termina dividido nos dois botões de download, que se pareiam. Tudo o que é dado é legível nas pontas e vira glifos hexadecimais no meio.

O mundo é grafite e verde-água. A superfície é escura e calma (ou papel frio no tema claro), sem cartões decorativos nem grade de recursos; a prova são as capturas reais do app, emolduradas como telas, e dois aparelhos desenhados em CSS. O verde aparece onde algo está acontecendo ou está confirmado: o fio, o pacote, o ponto aceso de uma estação, o botão principal. A tipografia é de exposição grande e apertada (Funnel Display), com texto corrido em Funnel Sans e a mono reservada para o que é dado de verdade.

O movimento é uma função pura da posição da rolagem: nada fixa a página, nada sequestra o scroll, e subir a página rebobina tudo exatamente. Com movimento reduzido, a história inteira aparece em repouso, com o fio já desenhado e os apps já pareados.

**Key Characteristics:**
- Um fio contínuo em SVG, em duas camadas (atrás e à frente dos aparelhos), com rastro curto de glifos hex.
- Capturas reais do app que se revelam a partir de um campo de glifos por uma máscara radial.
- MacBook e Android desenhados em CSS, sem mockups em imagem.
- Verde-água como sinal de trânsito e de confirmação, nunca como decoração de fundo.
- Dois temas completos (escuro padrão, claro via `data-theme="light"`), com tokens espelhados.
- Rolagem nativa, reversível, sem seções fixadas.

## Colors

Grafite neutro quase sem croma, com um único acento verde-água em duas intensidades (linha e preenchimento) e um vermelho reservado para a negação da internet.

### Primary
- **Verde-água do fio** (`verde-agua` no escuro, `verde-agua-claro` no claro): a cor do fio aceso, dos glifos em trânsito, do ponto de estação ativo, dos dois-pontos das horas, do anel de foco, dos destaques `<b>` de status e das palavras-chave dentro das etiquetas da planta. No tema claro o fio desenhado usa `fio-claro`, um verde mais luminoso que o texto, para que a linha de 1,7px não pese.
- **Verde de preenchimento** (`verde-preenchimento`, igual nos dois temas): o fundo do botão principal, da seleção de texto, da barra de esvaziamento do código e do link de pular. O texto sobre ele é sempre `tinta-sobre-verde`, nunca branco.

### Tertiary
- **Vermelho de bloqueio** (`alerta` / `alerta-claro`): só o X sobre a saída para a internet na planta da casa. Não é cor de erro de interface.
- **Verde da cifra** (`cifra` / `cifra-clara`): o texto cifrado em hex no painel "na rede · TLS 1.3" e o texto cifrado do pacote quando ele está no meio do caminho. Mais escuro que o verde do fio porque é dado ilegível por definição, mas ainda legível como texto.

### Neutral
- **Grafite de fundo** (`grafite-fundo` / `papel-fundo`): o fundo da página.
- **Grafite de superfície** (`grafite-superficie` / `papel-superficie`): o fundo das molduras de captura, da tela do Mac e da planta.
- **Grafite elevado** (`grafite-elevado` / `papel-elevado`): o aviso de código, os chips do pareamento.
- **Tinta** (`tinta` / `tinta-clara`): títulos e valores. **Tinta média** (`tinta-media` / `tinta-media-clara`): subtítulos, parágrafos, a segunda metade dos títulos. **Tinta tênue** (`tinta-tenue` / `tinta-tenue-clara`): legendas, requisitos, rótulos de dados.
- **Borda e fio de cabelo** (`borda`, `fio-de-cabelo` e as versões claras): contornos de 1px das molduras e as linhas que separam listas, tabela e rodapé. São translúcidas para servir aos dois temas.
- **Tela do Android** (`tela-android`, `cartao-android`, `tela-android-clara`): o fundo e os cartões da tela desenhada do celular, iguais ao canvas do app Android.

### Named Rules
**The Sinal Rule.** O verde-água marca trânsito ou confirmação: o fio, o pacote, o que está aceso, o que foi conferido. Um elemento parado e sem estado não fica verde.

**The Dois Temas Rule.** Todo token de cor existe nos dois temas. Uma cor nova entra como par (escuro e claro) em `:root` e `:root[data-theme="light"]`, nunca como hex solto num componente.

## Typography

**Display Font:** Funnel Display (com system-ui), auto-hospedada, pesos 300 a 800 variáveis.
**Body Font:** Funnel Sans (com system-ui), auto-hospedada, pesos 300 a 800 variáveis.
**Label/Mono Font:** Geist Mono (com ui-monospace, SF Mono, Menlo), auto-hospedada, pesos 400 a 600.

**Character:** A Funnel Display dá títulos largos, apertados e um pouco técnicos; a Funnel Sans, da mesma família, mantém o texto corrido calmo e próximo. A Geist Mono é o material do fio: hex, TLS, horários de expiração, tamanhos de arquivo.

### Hierarchy
- **Display** (600, 76px, 0,96, -0,04em): o título do hero. Cai para 60px abaixo de 1100px e 42px abaixo de 720px. A segunda metade do título vai em peso 300 e tinta média.
- **Headline** (600, 60 a 64px, 1, -0,04em): os títulos de seção ("Um dia comum", "O fio não sai de casa.", "Um app em cada ponta do fio."). 52px no empilhado, 36 a 38px no celular. Mesmo truque de duas vozes: segunda metade em 300.
- **Hora** (200, 96px, 0,82, -0,04em, algarismos tabulares): os horários das estações do dia (09:12, 11:40...). Os dois-pontos em verde-água. 72px no celular.
- **Title** (600, 38px, 1,04, -0,03em): a frase de cada estação. 28px no celular. Variantes menores: 30px nos nomes das pontas (Mac, Android) e 18px nos fatos de privacidade.
- **Lede** (400, 18,5px, 1,55): subtítulo do hero, até 29em. Parágrafos de estação usam 17px/1,55 até 34em; a introdução da privacidade 18px até 36em.
- **Body** (400, 16px, 1,5): texto base.
- **Caption** (400, 14px, 1,55, tinta tênue): requisitos, status do demo, nota de captura, edição de cada estação.
- **Data** (Geist Mono 500, 10,5 a 13px): hex do fio e do painel cifrado, `TLS 1.3`, tempos de expiração, tamanho e contagem de blocos.

### Named Rules
**The Mono é Dado Rule.** A Geist Mono só veste o que é dado de fato: hex, protocolo, horários, tamanhos, contagens. Frase em português vai em Funnel Sans, mesmo quando pequena.

**The Duas Vozes Rule.** Títulos grandes têm uma afirmação em 600 e um complemento em 300 com tinta média (ou verde-água, quando o complemento é o próprio fio: "de casa."). Nunca um rótulo pequeno acima do título.

## Layout

Página única em coluna, com uma calha à esquerda por onde o fio corre. O conteúdo das seções começa em `margem-secao` (120px) da borda esquerda; o fio e os pontos das estações ficam na `calha` (56px). Lateral direita de 64px.

- **Hero:** grade de duas colunas, texto à esquerda (380 a 560px) e a cena dos aparelhos à direita, com o seletor de demonstração abaixo do texto. A cena é desenhada em 812 x 830px e escalada por `--k` para o espaço que recebe; nunca é redesenhada por breakpoint.
- **Estações do dia:** grade de 400px + restante, 64px de intervalo, 120px de respiro entre estações. A estação larga (foto) põe a hora e o texto em linha e a captura em largura total.
- **Privacidade:** planta (até 700px, proporção 700:640, limitada pela altura da tela) à esquerda e o painel de cifra (260 a 380px) à direita; depois uma faixa de cinco camadas e quatro fatos.
- **Downloads:** duas pontas lado a lado com 56px de intervalo, cada uma aberta por um fio de cabelo no topo.

**Responsivo:**
- **Até 1100px (empilhado):** `margem-secao` cai para 96px; o hero vira uma coluna (texto, cena, demo); estações em uma coluna; planta + painel de 220px; camadas em 3 colunas, fatos em 2.
- **Até 720px (celular):** calha de 18px, margem de 44px; navegação some (fica marca, tema e Baixar); botões do hero empilhados em largura total; a cena passa para 1000px de altura com o Mac mais baixo e o Android ampliado 1,55x; o aviso de código desce para a base da captura; o painel de blocos sai de cima da captura e fica abaixo; a planta ocupa a largura e a nota do certificado some; as pontas empilham com 72px de intervalo.

## Elevation & Depth

Sistema plano com profundidade física só nos objetos. A página não tem cartões flutuando; a profundidade vem de três coisas: as camadas do fio (atrás e à frente dos aparelhos), sombras longas e muito difusas sob aparelhos e capturas, e um contorno de 1px em vez de borda.

### Shadow Vocabulary
- **Contorno** (`box-shadow: 0 0 0 1px var(--edge)`): toda moldura de captura, aviso e planta. Substitui a borda.
- **Contorno de sinal** (`0 0 0 1px color-mix(in srgb, var(--teal) 30 a 45%, transparent)`): o pacote, o painel de blocos e os chips de pareamento, que carregam dado em trânsito.
- **Queda de captura** (`0 50px 100px -50px var(--shadow)`): sombra longa e deslocada sob as capturas das estações.
- **Queda de aviso** (`0 40px 70px -20px var(--shadow)`; `0 30px 60px -20px` no painel de blocos; `0 22px 40px -16px` no pacote): o que pousa sobre a captura.
- **Aparelho** (`0 60px 120px -50px` no Mac, `0 50px 80px -30px` + `0 18px 30px -18px` no Android): sombra de objeto sobre mesa, com um piso radial sob o Mac.

No tema claro a sombra é azul-acinzentada (`rgba(40,60,90,.35)`), não preta.

### Named Rules
**The Contorno, não Brilho Rule.** Anéis de 1 a 2px com espalhamento e sem desfoque marcam bordas e estados. Brilho difuso centrado (sombra sem deslocamento com desfoque) não existe no sistema.

**The Sombra Cai Rule.** Toda sombra de desfoque tem deslocamento vertical e espalhamento negativo: cai sob o objeto como luz de cima.

## Shapes

Cantos suaves que crescem com o tamanho do objeto: 7 a 9px em ícones e blocos, 12px nos alvos de encaixe, 14px no pacote, 16px no painel de blocos, 18px nas capturas, 20px no aviso e na planta, 24px na tampa do Mac, 26px no player, 42px no corpo do Android. Tudo o que é controle (botões, seletor, chips, campos de texto falsos) é pílula (999px). Separadores são fios de cabelo horizontais de 1px; não há bordas verticais.

O fio tem 1,7px com pontas arredondadas e um halo de 7px a 10% de opacidade; a trilha fantasma tem 1,2px a 13%. Na planta, as paredes têm 5px com cantos quadrados e espessura fixa (`vector-effect: non-scaling-stroke`), para que o recuo da câmera não engrosse as linhas.

## Components

### Buttons
- **Shape:** pílula (999px), 50px de altura, ícone de traço de 18px à esquerda quando há.
- **Primary:** fundo `verde-preenchimento`, texto `tinta-sobre-verde`, Funnel Sans 600 16px, 0 22px. É sempre o download do Mac ou o Baixar da navegação.
- **Ghost:** sem fundo, contorno interno de 1px em tinta a 22%, texto em tinta. É o download do Android.
- **Hover / Focus:** sobe 1px (`translateY(-1px)`, 250ms, curva de saída); o primário clareia para `verde-preenchimento-hover`. Foco: contorno de 2px verde-água a 3px de distância.
- **Pareado:** no final, os dois botões ganham um anel verde-água a 6px de distância (o contorno transparente acende), e o fantasma ganha um véu verde a 14% com contorno sólido.
- **Small:** 40px de altura, 0 18px, 14,5px (navegação).

### Seletor de demonstração
- **Style:** grupo de pílulas sobre um trilho em tinta a 4% com contorno de 1px; cada opção com ícone de traço de 15px e Funnel Sans 500 14,5px em tinta média.
- **State:** a opção ativa (`aria-pressed="true"`) inverte para fundo `tinta` e texto `grafite-fundo`. Rola na horizontal no celular, sem barra.

### Cards / Containers
- **Moldura de captura:** canto de 18px, fundo de superfície, contorno de 1px + queda de captura, reflexo diagonal a 5% por cima. Só contém capturas reais do app.
- **Aviso de código:** 330px, canto de 20px, fundo elevado, 18 x 20px de padding; número em Funnel Display 600 52px com algarismos tabulares; tempo restante em mono; uma barra de esvaziamento de 3px em verde de preenchimento.
- **Painel de blocos:** grade de cinco blocos de 44px, canto de 7px, hex em mono; bloco conferido com contorno verde a 50%, bloco atual com contorno sólido e véu a 8%, e um traço de progresso de 2px na base.

### Navigation
- Barra de 72px sem fundo nem borda, no fluxo da página. Marca em Funnel Display 600 18px com logo de 26px; links em tinta média que vão a tinta no hover; botão de tema redondo de 40px com contorno de 1px; Baixar pequeno primário. No celular: 60px, sem links.
- Uma barra de progresso de 2px em verde-água a 80% no topo da tela, ligada à rolagem.

### O fio (assinatura)
- **Camadas:** dois SVG absolutos sobre a página inteira, um atrás dos aparelhos e das capturas (z 2, traço a 55%) e outro à frente (z 9, traço cheio). Cada segmento tem trilha fantasma, halo e traço aceso desenhado por `stroke-dashoffset`.
- **Rastro de glifos:** dígitos hex em Geist Mono 500 9px, alternando lados do fio a cada 11px, visíveis só nos 150px logo atrás da cabeça e esmaecendo até zero. Nunca uma coluna de caracteres.
- **Estações:** um ponto de 13px na calha; apagado é um anel verde a 50%, aceso é verde cheio.
- **Divisão final:** o fio se divide em dois ramos que chegam a cada botão de download, e um arco curto entre as pontas desenha o pareamento.

### Pacote
- Chip de canto 14px com avatar de 30px (canto 9px), título 600, detalhe em tinta média, e um sufixo em mono verde. Contorno de sinal + queda. Legível só perto das pontas; no meio do caminho troca título e detalhe por hex no verde da cifra.
- **Encaixe (morph):** perto de um alvo o pacote encolhe e desliza para dentro do elemento real em que vai virar; o alvo aparece com escala de 0,94 para 1 e desfoque de 6px para 0. Ao completar, um anel de 120px se expande e dez faíscas hex se espalham (900ms, só ao descer).
- **Desencaixe:** na estação de arquivo o caminho é inverso: o pacote sai da linha da captura e os blocos se conferem um a um.

### Revelação
- Cada captura é desenhada uma vez como campo de glifos hex num canvas (célula de 6,4px; verde onde a captura é verde, tinta no resto, alfa pela luminância). Uma máscara radial CSS mostra a imagem real dentro de um raio que cresce com a rolagem e os glifos fora dele, com 60px de transição e um brilho verde a 18% no centro durante a revelação.

### Aparelhos
- **MacBook:** tampa preta com câmera, tela de 736 x 546px com a captura real, base em gradiente de quatro tons (tokens `--base-*`, espelhados por tema) e piso radial.
- **Android:** corpo de 192 x 410px em gradiente metálico, tela no canvas do app Android, relógio em Funnel Display 300 40px, cartão de conexão e linhas de notificação; a linha em envio ganha um contorno interno de 1,5px verde.

### Planta da privacidade
- SVG de uma casa em paredes `plan-wall`, nomes dos cômodos em 11px maiúsculo com 0,08em, a área do Wi‑Fi tracejada em verde a 28%, a rota do celular ao Mac em verde e a saída para a internet riscada em vermelho. A câmera começa ampliada 2,6x (2,2x no celular) sobre o celular e recua para a casa inteira enquanto a seção rola normalmente. Ao lado, três linhas (no celular, na rede, no Mac) acendem em sequência; a do meio é hex no verde da cifra.

### Movimento
- **Tudo da rolagem:** cada quadro é função de `scrollY`; subir rebobina. Nenhuma seção é fixada.
- **Curvas:** saída `cubic-bezier(.16,1,.3,1)` para transições CSS e pulsos; no motor, cúbica in-out para trajetos e cúbica de saída para encaixes.
- **CSS view():** só os numerais das horas entram com desfoque de 4px, 18px de subida e 50% de opacidade até o normal; mais a barra de progresso. Nada mais usa animação ligada à vista.
- **Movimento reduzido:** o motor não roda; o fio aparece inteiro, o pacote some, todos os pontos acendem, os encaixes ficam no lugar, a planta fica aberta e o final mostra "Pareado." com o texto completo. Sem JavaScript, o fio não aparece e o conteúdo fica estático.

## Do's and Don'ts

### Do:
- **Do** fazer cada novo movimento como função da posição da rolagem, reversível, sem fixar seções.
- **Do** renderizar a história inteira em repouso quando `prefers-reduced-motion: reduce`.
- **Do** usar capturas reais do app com dados de exemplo dentro da moldura de 18px, nos dois temas (`-escuro` e `-claro`).
- **Do** reservar a Geist Mono para dado de fato: hex, TLS, horários, tamanhos, contagens.
- **Do** declarar toda cor nova como par de tokens em `:root` e `:root[data-theme="light"]`.
- **Do** usar contornos de 1px (`0 0 0 1px`) em vez de bordas, e fios de cabelo horizontais para separar listas.
- **Do** manter o verde-água para trânsito e confirmação; o resto da página é grafite e tinta.

### Don't:
- **Don't** colocar rótulos pequenos acima de títulos (eyebrows, kickers); o título fala sozinho em duas vozes.
- **Don't** usar mono como fantasia em frases ou rótulos em português.
- **Don't** usar brilhos difusos sem deslocamento (sombra centrada com desfoque) como decoração.
- **Don't** fixar a página ou sequestrar a rolagem para contar a história.
- **Don't** voltar à grade de cartões de recursos com print no hero.
- **Don't** usar mockups de aparelho em imagem; os aparelhos são CSS.
- **Don't** usar `view()` em outros elementos além dos numerais das horas e da barra de progresso.
