-- Define la ruta donde se instalará lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

-- Clona lazy.nvim si no existe
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", -- última versión estable
    lazypath,
  })
end

-- Agrega lazy.nvim al 'runtime path' de Neovim
vim.opt.rtp:prepend(lazypath)

-- Ahora requiere y configura lazy con tu configuración
require("lazy").setup {
  spec = {
    { "LazyVim/LazyVim", import = "lazyvim.plugins" },
    { import = "plugins" },
    { import = "plugins.ui" },
    { import = "plugins.tools" },
    { import = "plugins.lang" },
  },

  defaults = {
    lazy = true,
    version = false,
  },

  install = { colorscheme = { "kanagawa" } },

  checker = {
    enabled = false,
    notify = false,
  },

  performance = {
    rtp = {
      disabled_plugins = {
        "2html_plugin", "tohtml", "getscript", "getscriptplugin",
        "gzip", "logipat", "netrw", "netrwplugin", "netrwsettings",
        "netrwfilehandlers", "matchit", "tar", "tarplugin", "rrhelper",
        "spellfile_plugin", "vimball", "vimballplugin", "zip", "zipplugin",
        "tutor", "rplugin", "syntax", "synmenu", "optwin", "compiler",
        "bugreport", "ftplugin",
      },
    },
  },
}
