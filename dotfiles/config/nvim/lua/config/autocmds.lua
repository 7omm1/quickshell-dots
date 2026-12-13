-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
-- Add any additional autocmds here

local function augroup(name)
  return vim.api.nvim_create_augroup("lazyvim_" .. name, { clear = true })
end

vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup "global_indent",
  callback = function()
    vim.bo.shiftwidth = 2
    vim.bo.tabstop = 2
    vim.bo.expandtab = true
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = augroup "autoformat",
  pattern = { "lua", "scss" },
  callback = function()
    vim.b.autoformat = true
  end,
})
-- Restaurar lualine después de kanagawa
vim.api.nvim_create_autocmd("ColorScheme", {
  pattern = "kanagawa",
  callback = function()
    vim.api.nvim_set_hl(0, "StatusLine", { bg = "#1f1f28", fg = "#dcd7ba" })
    vim.api.nvim_set_hl(0, "StatusLineNC", { bg = "#1f1f28", fg = "#727169" })
    vim.api.nvim_set_hl(0, "WinSeparator", { fg = "#363646", bg = "NONE" })
    vim.api.nvim_set_hl(0, "NeoTreeNormal", { bg = "NONE" })
    vim.api.nvim_set_hl(0, "NeoTreeNormalNC", { bg = "NONE" })
    vim.api.nvim_set_hl(0, "NeoTreeEndOfBuffer", { bg = "NONE" })
  end,
})

-- En archivos LaTeX, F5 compila el PDF y lo abre en Zathura.
local function configure_latex_preview(event)
    vim.keymap.set("n", "<F5>", function()
      if vim.fn.executable "latexmk" == 0 then
        vim.notify("Falta latexmk. Instala los paquetes de LaTeX para previsualizar.", vim.log.levels.ERROR)
        return
      end
      if vim.fn.executable "zathura" == 0 then
        vim.notify("Falta el visor PDF Zathura.", vim.log.levels.ERROR)
        return
      end

      vim.cmd.write()
      local file = vim.api.nvim_buf_get_name(event.buf)
      local directory = vim.fn.fnamemodify(file, ":h")
      local pdf = vim.fn.fnamemodify(file, ":r") .. ".pdf"
      vim.notify("Compilando LaTeX...", vim.log.levels.INFO)
      vim.system({ "latexmk", "-pdf", "-interaction=nonstopmode", "-halt-on-error", "-file-line-error", file }, {
        cwd = directory,
        text = true,
      }, function(result)
        vim.schedule(function()
          if result.code ~= 0 then
            vim.notify("Error al compilar LaTeX:\n" .. (result.stdout or "") .. (result.stderr or ""), vim.log.levels.ERROR)
            return
          end
          vim.fn.jobstart({ "zathura", pdf }, { detach = true })
          vim.notify("PDF actualizado: " .. pdf, vim.log.levels.INFO)
        end)
      end)
    end, { buffer = event.buf, desc = "Compilar y previsualizar LaTeX" })
end

vim.api.nvim_create_autocmd("FileType", {
  group = augroup "latex_preview",
  pattern = "tex",
  callback = configure_latex_preview,
})

for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
  if vim.bo[buffer].filetype == "tex" then
    configure_latex_preview({ buf = buffer })
  end
end

-- En archivos Markdown, F5 abre/cierra la vista previa en el navegador:
-- HTML con estilo GitHub (oscuro) e imágenes, actualizado en vivo.
-- También está disponible en <leader>cp.
local function configure_markdown_preview(event)
  vim.keymap.set("n", "<F5>", function()
    require("lazy").load { plugins = { "markdown-preview.nvim" } }
    vim.cmd "MarkdownPreviewToggle"
  end, { buffer = event.buf, desc = "Vista previa de Markdown (navegador)" })
end

vim.api.nvim_create_autocmd("FileType", {
  group = augroup "markdown_preview",
  pattern = { "markdown", "markdown.mdx" },
  callback = configure_markdown_preview,
})

for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
  local ft = vim.bo[buffer].filetype
  if ft == "markdown" or ft == "markdown.mdx" then
    configure_markdown_preview({ buf = buffer })
  end
end
