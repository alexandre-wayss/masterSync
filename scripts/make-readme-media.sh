#!/usr/bin/env bash
# Gera as imagens e GIFs do README a partir das telas renderizadas pelos testes (dados de exemplo, nada de aparelho real).
#
#   NEXUS_RENDER_SCALE=2 swift test --package-path macOS --filter "ShellRenderTests|MiniPlayerRenderTests|OnboardingFlowTests"
#   NEXUS_README_MEDIA=1 swift test --package-path macOS --filter ReadmeMediaTests
#   scripts/make-readme-media.sh [pasta-das-telas] [pasta-das-janelas]
#
# As janelas (barra de abas do app + cada tela) vêm de ReadmeMediaTests; player, primeiro uso, barra de menu e aviso vêm
# das capturas de ShellRenderTests. Precisa do ffmpeg. Os arquivos saem em docs/media/.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
shots="${1:-/private/tmp/claude-501/redesign}"
windows="${2:-/private/tmp/claude-501/readme}"
out="$repo/docs/media"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"

W=1000; H=638
DARK=0x000000; LIGHT=0xFFFFFF
# Ajusta a janela inteira à largura do quadro.
frame() { # entrada saída
  ffmpeg -v error -y -i "$1" -vf "scale=$W:$H:flags=lanczos" "$2"
}
gif() { # saída delay_por_quadro quadros...
  local name="$1" delay="$2"; shift 2
  local i=0
  rm -f "$work"/g_*.png
  for f in "$@"; do i=$((i + 1)); cp "$f" "$work/g_$(printf '%02d' $i).png"; done
  ffmpeg -v error -y -framerate "$(awk "BEGIN{print 1/$delay}")" -i "$work/g_%02d.png" \
    -vf "split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" -loop 0 "$out/$name"
}

screens=(visao-geral sms fotos arquivos armazenamento apps)

tour() { # tema
  local theme="$1" n=0
  local files=()
  for s in "${screens[@]}"; do
    n=$((n + 1)); frame "$windows/$s-$theme.png" "$work/t_${theme}_${n}.png"; files+=("$work/t_${theme}_${n}.png")
  done
  gif "tour-$theme.gif" 2.6 "${files[@]}"
}

tour escuro
tour claro

# Escuro e claro lado a lado no tempo, tela por tela.
pair() { # nome
  frame "$windows/$1-escuro.png" "$work/p_a.png"
  frame "$windows/$1-claro.png" "$work/p_b.png"
  gif "$1.gif" 1.8 "$work/p_a.png" "$work/p_b.png"
}
pair visao-geral
pair sms
pair fotos
pair arquivos

# Janelas estáticas.
for s in "${screens[@]}"; do
  for t in escuro claro; do
    ffmpeg -v error -y -i "$windows/$s-$t.png" -vf "scale=1240:-1:flags=lanczos" "$out/$s-$t.png"
  done
done

# Mini player: recolhido e expandido.
for t in escuro claro; do
  ffmpeg -v error -y -i "$shots/mini-player-$t-mini.png" -vf "scale=560:-1" "$out/mini-player-$t-recolhido.png"
  ffmpeg -v error -y -i "$shots/mini-player-$t-completo.png" -vf "scale=420:-1" "$out/mini-player-$t-expandido.png"
done

# Primeiro uso (boas-vindas e escolha de recursos), painel da barra de menu e aviso personalizado.
for t in escuro claro; do
  ffmpeg -v error -y -i "$shots/onboarding-welcome-$t.png" -vf "scale=420:-1" "$out/onboarding-boas-vindas-$t.png"
  ffmpeg -v error -y -i "$shots/onboarding-features-$t.png" -vf "scale=420:-1" "$out/onboarding-recursos-$t.png"
  ffmpeg -v error -y -i "$shots/painel-barra-de-menu-$t.png" -vf "scale=360:-1" "$out/barra-de-menu-$t.png"
  ffmpeg -v error -y -i "$shots/aviso-editorial-$t.png" -vf "scale=440:-1" "$out/aviso-$t.png"
done
echo "Pronto: $out"
ls -la "$out" | awk '{print $5, $9}'
