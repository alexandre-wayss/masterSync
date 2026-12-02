# Site do masterSync

Página de apresentação do app de Mac e Android. HTML, CSS e JavaScript puros, sem build e sem dependências.

## Ver localmente

```bash
cd site
python3 -m http.server 4173
```

Abra <http://localhost:4173>. Abrir o `index.html` direto pelo Finder também funciona, mas os campos de glifos das capturas só aparecem quando a página é servida por HTTP (o canvas precisa ler os pixels das imagens).

## Estrutura

- `index.html`: a página. Primeira dobra com o MacBook e o Android, as estações do dia (09:12 código, 11:40 foto, 15:09 SMS, 16:05 arquivo, 18:30 música), a planta da privacidade e os downloads.
- `recursos.html`: o catálogo completo dos recursos, por categoria, com as duas edições do Android e todos os requisitos. A landing mostra a versão compacta (explorador) e leva a esta página.
- `css/style.css`: tokens dos temas escuro e claro (`:root` e `:root[data-theme="light"]`), layout e as animações de CSS ligadas à rolagem.
- `js/fio.js`: o fio. Desenha o caminho em SVG pela página inteira, move o pacote conforme a rolagem (reversível, sem prender a página), faz o encaixe nos elementos reais, o recuo da câmera na planta, o pareamento final, a demonstração da primeira dobra e a troca de tema.
- `js/recursos.js`: tema, filtro por edição e busca do catálogo (aceita `?q=` vindo da busca da landing).
- `js/glyph.js`: desenha cada captura uma vez como campo de caracteres hexadecimais; a revelação para a imagem real é uma máscara CSS.
- `assets/shots/`: capturas reais do app (geradas pelos testes de tela, dados de exemplo) em WebP, nos dois temas.
- `assets/fonts/`: Funnel Display, Funnel Sans e Geist Mono (WOFF2, hospedadas aqui).

Com "reduzir movimento" ativado no sistema, a página mostra a história inteira em repouso: fio completo, elementos encaixados, planta com a rota e o pareamento concluído.

## Downloads

Os botões apontam para `releases/latest/download/` do repositório `masterCorehub/masterSync`. Cada release precisa ter estes arquivos, com exatamente estes nomes:

- `MasterSync-macOS.dmg`
- `MasterSync-Android-Direto.apk`

A edição Completa do Android é instalada pelo USB; a página leva ao guia no README.

## Publicar no Vercel

Importar o repositório, diretório raiz `site/`, preset "Other", sem comando de build.
