-- Prepare one frame for the README screenshots.
--
-- The render script (render.sh) writes a small spec, sets `_G.__shot`, and
-- luafiles this file inside the running Neovim. The spec fields:
--   file  string  path of the buffer to open
--   line  number  cursor line; `zb` puts it at the foot of the window
--   kind  string  "code" (default) or "picker"
local shot = _G.__shot or {}
local kind = shot.kind ~= '' and shot.kind or 'code'

local function close_floats()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_config(w).relative ~= '' then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
end

-- The biggest non-floating window is the editor itself: a notification or a
-- completion menu may own the current window when the spec arrives.
local function main_window()
  local best, area = nil, -1
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    local cfg = vim.api.nvim_win_get_config(w)
    if cfg.relative == '' then
      local a = vim.api.nvim_win_get_width(w) * vim.api.nvim_win_get_height(w)
      if a > area then best, area = w, a end
    end
  end
  return best
end

close_floats()
local win = main_window()
if not win then return 'no window' end
vim.api.nvim_set_current_win(win)

if shot.file and shot.file ~= '' then
  vim.cmd.edit(vim.fn.fnameescape(shot.file))
end

-- Line numbers earn their place in a colorscheme shot: they show LineNr and
-- CursorLineNr, which the author's own config keeps off.
for _, w in ipairs(vim.api.nvim_list_wins()) do
  vim.wo[w].number = true
  vim.wo[w].relativenumber = true
  vim.wo[w].scrolloff = 0
end

local line = tonumber(shot.line) or 0
if line > 0 then
  line = math.min(line, vim.api.nvim_buf_line_count(0))
  vim.api.nvim_win_set_cursor(win, { line, 0 })
  vim.cmd('normal! zb')
end

-- Transient chrome (linter/LSP messages, progress) does not belong in a frame.
pcall(vim.diagnostic.reset)
pcall(vim.cmd, 'silent! Noice dismiss')
pcall(vim.cmd, 'silent! messages clear')
vim.api.nvim_echo({ { '' } }, false, {})
vim.cmd.redraw()

if kind == 'picker' then
  -- The picker lists the directory of the file on screen: a real tree, and the
  -- frame stays about the code in it.
  local dir = vim.fn.fnamemodify(shot.file ~= '' and shot.file or vim.fn.getcwd(), ':h')
  local ok, Snacks = pcall(require, 'snacks')
  if ok then
    Snacks.picker.files({ cwd = dir })
    vim.cmd.redraw()
  end
end

return ('shot %s (%s)'):format(tostring(shot.file), kind)
