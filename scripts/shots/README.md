# Screenshots

`render.sh` renders the frames linked from the READMEs. They are **release assets**
of the [`shots`](https://github.com/neg-serg/neg.nvim/releases/tag/shots) release, not
files in the tree: a branch would not help, because `git clone` fetches every branch,
while release assets stay outside the pack and a clone of this repository carries no
screenshots. `docs/shots/` is git-ignored and is only the render output directory.

## How it works

1. A private `Xvfb` screen (`3840x2160x24`, GLX, software GL) hosts one kitty window
   that fills it. `WAYLAND_DISPLAY` is cleared first, otherwise kitty would pick the
   real Wayland session and the window would land on the user's screen.
2. Neovim starts with the user's own config, so a frame shows the theme as it is used:
   heirline statusline, Tree-sitter, snacks.nvim. `vim.lsp.enable` is stubbed out —
   a shot needs the colours, not a language server's progress messages.
3. `shot.lua` opens the file, turns line numbers on (the author's config keeps them
   off), puts the cursor line at the foot of the window, dismisses transient messages
   and, for `kind = picker`, opens the file picker on the file's directory.
4. The Xvfb framebuffer (`fbdir/Xvfb_screen0`, XWD) is copied and downscaled 2x with
   ImageMagick. 3840x2160 with the font at 27 becomes a 1920x1080 frame with text of
   the same weight as on a HiDPI screen, at a size that survives a README.

## Requirements

- Xvfb with GLX (`XVFB_BIN` overrides the lookup; on NixOS the store path is used)
- kitty, Neovim with `neg.nvim` installed in the user config, ImageMagick
- the sample files in `shots.tsv`, listed relative to `$SHOT_FILE_ROOT` (default
  `~/src`) — they are the author's own repositories

## Usage

```sh
scripts/shots/render.sh                      # every frame into docs/shots/
SHOT_ONLY=lua,rust scripts/shots/render.sh   # just these
SHOT_FONT=30 scripts/shots/render.sh         # bigger text, fewer columns and rows
SHOT_OUT=/tmp/shots scripts/shots/render.sh  # preview outside the repo
```

`shots.tsv` holds one frame per line: `name`, `file`, `cursor line`, `kind`
(`code` or `picker`).

## Publishing

```sh
scripts/shots/render.sh
gh release upload shots docs/shots/*.png --clobber
```

The READMEs link `https://github.com/neg-serg/neg.nvim/releases/download/shots/<name>.png`,
so the frame names in `shots.tsv` are the asset names and stay stable across refreshes.
