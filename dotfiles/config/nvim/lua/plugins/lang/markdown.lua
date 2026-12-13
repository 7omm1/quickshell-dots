return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = "markdown",
    -- Los .md se abren en crudo; la vista previa se abre en el navegador.
    opts = { enabled = false },
  },
  {
    "iamcco/markdown-preview.nvim",
    ft = "markdown",
    cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
    build = function()
      require("lazy").load { plugins = { "markdown-preview.nvim" } }
      vim.fn["mkdp#util#install"]()
    end,
    keys = {
      {
        "<leader>cp",
        ft = "markdown",
        "<cmd>MarkdownPreviewToggle<cr>",
        desc = "Markdown Preview",
      },
    },
    config = function()
      -- Vista previa HTML local con estilo GitHub y refresco en vivo.
      vim.g.mkdp_auto_close = 1
      vim.g.mkdp_refresh_slow = 0
      vim.cmd [[do FileType]]
    end,
  },
}
