-- ═══════════════════════════════════════════════════════════════
--  Yazi — init.lua
--  Inicialización de plugins y pequeños extras de integración.
-- ═══════════════════════════════════════════════════════════════

-- Borde completo con esquinas redondeadas.
require("full-border"):setup { set = "rounded" }

-- Estado de Git visible en la lista de archivos.
require("git"):setup { order = 1500 }

-- MIME por extensión: más rápido al listar directorios grandes.
require("mime-ext"):setup()

-- Enter inteligente; respeta la selección múltiple.
require("smart-enter"):setup { open_multi = true }
