-- Checks the highlight groups for Neovim plugins.
-- Run from the repository root: nvim --clean --headless -l test/plugins.lua

vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.o.termguicolors = true
vim.cmd.colorscheme('srcery')

local failed = 0
local function check(ok, message)
  if not ok then
    failed = failed + 1
    print('FAIL ' .. message)
  end
end

local function get(group)
  return vim.api.nvim_get_hl(0, { name = group, link = false })
end

-- WCAG contrast ratio, from 1 (same color) to 21 (black on white)
local function contrast(a, b)
  local function luminance(color)
    local sum = 0
    for shift, weight in pairs({ [16] = 0.2126, [8] = 0.7152, [0] = 0.0722 }) do
      local c = bit.band(bit.rshift(color, shift), 0xff) / 255
      sum = sum + weight * (c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4)
    end
    return sum
  end
  local x, y = luminance(a), luminance(b)
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

-- Diff signs use the palette, not the defaults of Neovim.
for group, color in pairs({ Added = 'green', Changed = 'yellow', Removed = 'red' }) do
  local want = vim.g['srcery_' .. color]:lower()
  local got = ('#%06x'):format(get(group).fg or 0)
  check(got == want, ('%s is %s, expected %s'):format(group, got, want))
end

-- Each mode is readable and looks different from the bar and the other modes.
local seen = { [get('MiniStatuslineFilename').bg or -1] = 'the bar' }
for _, mode in ipairs({ 'Normal', 'Insert', 'Visual', 'Replace', 'Command', 'Other' }) do
  local hl = get('MiniStatuslineMode' .. mode)
  if hl.fg and hl.bg then
    local ratio = contrast(hl.fg, hl.bg)
    -- 4.5 is the WCAG minimum for normal text.
    check(ratio >= 4.5, ('mode %s has contrast %.1f'):format(mode, ratio))
    check(not seen[hl.bg], ('mode %s has the same background as %s'):format(mode, seen[hl.bg]))
    seen[hl.bg] = mode
  else
    check(false, ('mode %s is not defined'):format(mode))
  end
end

-- The picker has the editor background, and its current row stands out from it.
local normal = get('Normal').bg
check(get('MiniPickNormal').bg == normal, 'MiniPickNormal has another background than Normal')
local row = get('MiniPickMatchCurrent').bg
check(row and contrast(row, normal) >= 1.8, 'MiniPickMatchCurrent is hard to see')
-- Set by mini.pick itself to this group.
local match = get('DiagnosticFloatingHint').fg
check(row and contrast(match, row) >= 4.5, 'matched letters are hard to read on the current row')

-- Hints stay visible on text that has the same color.
for _, group in ipairs({ 'QuickScopePrimary', 'QuickScopeSecondary' }) do
  check(get(group).underline, group .. ' is not underlined')
end

-- Diagnostics color the underline and leave the color of the code alone.
for _, severity in ipairs({ 'Error', 'Warn', 'Info', 'Hint' }) do
  local hl = get('DiagnosticUnderline' .. severity)
  check(hl.sp and not hl.fg, 'DiagnosticUnderline' .. severity .. ' colors the text')
end

-- Options take effect.
check(get('@markup.strikethrough').strikethrough, 'strikethrough is off by default')
vim.g.srcery_strikethrough = 0
vim.g.srcery_undercurl = 0
vim.g.srcery_background = 'NONE'
vim.g.srcery_background_cterm = nil
vim.cmd.colorscheme('srcery')
check(not get('@markup.strikethrough').strikethrough, 'srcery_strikethrough = 0 has no effect')
check(get('DiagnosticUnderlineError').underline, 'diagnostics are invisible without undercurl')
check(not get('Normal').bg and not get('Normal').ctermbg, 'background NONE is not transparent')

print(failed == 0 and 'ok' or failed .. ' failed')
os.exit(failed == 0 and 0 or 1)
