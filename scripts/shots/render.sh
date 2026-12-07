#!/usr/bin/env bash
# Render the README screenshots without touching the desktop session.
#
# The frames are real Neovim TUIs: a private Xvfb screen hosts kitty, Neovim
# draws the configured colourscheme in it, and the X framebuffer is dumped to
# an image. Nothing appears on the user's monitor, so a locked or busy session
# makes no difference.
#
# Layout: a 3840x2160 framebuffer with the font twice the size of a 1920x1080
# frame (font 27 -> cell 27x67 px there), downscaled 2x with Lanczos on the way
# out. That is the 2x rendering a HiDPI monitor does, so the text keeps its
# shape at 1920x1080 in the README.
#
# Requirements: Xvfb (with GLX), kitty, Neovim with this colourscheme installed
# in the user config, ImageMagick. Paths are the author's: sample files come
# from $SHOT_FILE_ROOT (default ~/src), the theme from the user's Neovim config.
#
#   scripts/shots/render.sh                 # all frames -> docs/shots/
#   SHOT_ONLY=lua,rust scripts/shots/render.sh
#   SHOT_FONT=30 SHOT_SETTLE=2 scripts/shots/render.sh
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
out=${SHOT_OUT:-$repo/docs/shots}
list=${SHOT_LIST:-$here/shots.tsv}
root=${SHOT_FILE_ROOT:-$HOME/src}
width=${SHOT_WIDTH:-3840}
height=${SHOT_HEIGHT:-2160}
font=${SHOT_FONT:-27}
display=${SHOT_DISPLAY:-:97}
settle=${SHOT_SETTLE:-1.5}
only=${SHOT_ONLY:-}

find_xvfb() {
  if [ -n "${XVFB_BIN:-}" ]; then echo "$XVFB_BIN"; return; fi
  if command -v Xvfb >/dev/null 2>&1; then command -v Xvfb; return; fi
  ls -d /nix/store/*-xvfb-*/bin/Xvfb 2>/dev/null | sort -V | tail -1
}

xvfb=$(find_xvfb)
[ -x "${xvfb:-/nonexistent}" ] || { echo "render.sh: Xvfb not found (set XVFB_BIN)" >&2; exit 1; }
for tool in kitty nvim magick identify; do
  command -v "$tool" >/dev/null 2>&1 || { echo "render.sh: $tool not found" >&2; exit 1; }
done

tmp=$(mktemp -d)
sock=$tmp/nvim.sock
fbdir=$tmp/fb
spec=$tmp/spec.lua
mkdir -p "$fbdir" "$out"

cleanup() {
  [ -n "${kitty_pid:-}" ] && kill "$kitty_pid" 2>/dev/null || true
  [ -n "${xvfb_pid:-}" ] && kill "$xvfb_pid" 2>/dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

"$xvfb" "$display" -screen 0 "${width}x${height}x24" -dpi 96 \
  +extension GLX +render -nolisten tcp -fbdir "$fbdir" >"$tmp/xvfb.log" 2>&1 &
xvfb_pid=$!
sleep 2
[ -f "$fbdir/Xvfb_screen0" ] || { echo "render.sh: Xvfb did not start (see $tmp/xvfb.log)" >&2; cat "$tmp/xvfb.log" >&2; exit 1; }

# WAYLAND_DISPLAY would win over DISPLAY and put the window on the real session.
DISPLAY=$display env -u WAYLAND_DISPLAY kitty --class neg-shots \
  -o font_size="$font" -o hide_window_decorations=yes \
  -o initial_window_width="$width" -o initial_window_height="$height" \
  -o remember_window_size=no -o placement_strategy=top-left -o watcher=true \
  -e nvim --listen "$sock" \
  --cmd 'lua vim.lsp.enable=function() end; vim.lsp.start=function() end' \
  >"$tmp/kitty.log" 2>&1 &
kitty_pid=$!

for _ in $(seq 1 150); do
  nvim --server "$sock" --remote-expr '1' >/dev/null 2>&1 && break
  sleep 0.2
done
nvim --server "$sock" --remote-expr '1' >/dev/null 2>&1 || {
  echo "render.sh: nvim never answered (see $tmp/kitty.log)" >&2; cat "$tmp/kitty.log" >&2; exit 1
}
sleep 3   # lazy.nvim's deferred modules settle before the first frame

while IFS=$'\t' read -r name file line kind; do
  case "$name" in ''|'#'*) continue ;; esac
  if [ -n "$only" ]; then
    case ",$only," in *",$name,"*) ;; *) continue ;; esac
  fi
  path=$file
  case "$file" in /*) ;; *) path=$root/$file ;; esac
  [ -f "$path" ] || { echo "render.sh: $path not found, skipping $name" >&2; continue; }
  kind=${kind:-code}

  cat >"$spec" <<LUA
_G.__shot = { file = [[$path]], line = ${line:-0}, kind = [[$kind]] }
dofile([[$here/shot.lua]])
LUA
  nvim --server "$sock" --remote-expr "execute('luafile $spec')" >/dev/null
  sleep "$settle"
  if [ "$kind" = picker ]; then sleep 1; fi   # the list and its preview are filled async
  cp "$fbdir/Xvfb_screen0" "$tmp/$name.xwd"
  magick "$tmp/$name.xwd" -resize 50% -strip "$out/$name.png"
  printf '%-8s %s\n' "$name" "$(identify -format '%wx%h %b' "$out/$name.png")"
done <"$list"

echo "screenshots -> $out"
