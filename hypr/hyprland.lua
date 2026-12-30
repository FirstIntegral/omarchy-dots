-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- User override: keep ~/.local/bin ahead of Omarchy's bin dir so local copies
-- of omarchy commands (e.g. omarchy-launch-screensaver) win, including in
-- login shells. The idle service runs `bash -lc`, and env-bootstrap filters
-- ~/.local/bin out then re-inserts it before the system dirs, leaving an
-- inherited /usr/share/omarchy/bin ahead of it. On a package install that
-- dir is only symlinks into /usr/bin, so drop it from PATH.
local function local_first_path()
  local local_bin = (os.getenv("HOME") or "") .. "/.local/bin"
  local omarchy_path = (os.getenv("OMARCHY_PATH") or "/usr/share/omarchy"):gsub("/+$", "")
  local drop_omarchy_bin = omarchy_path == "/usr/share/omarchy"
  local omarchy_bin = omarchy_path .. "/bin"
  local dirs = { local_bin }
  local seen = { [local_bin] = true }
  for dir in (os.getenv("PATH") or ""):gmatch("[^:]+") do
    if not seen[dir] and not (drop_omarchy_bin and dir == omarchy_bin) then
      seen[dir] = true
      dirs[#dirs + 1] = dir
    end
  end
  return table.concat(dirs, ":")
end
hl.env("PATH", local_first_path())

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Workspaces tile (dwindle) by default. Placed after toggles, which loads the
-- saved layouts from ~/.local/state/omarchy/workspace-layouts/, so this wins over
-- a saved default (menu Appearance > Workspace Layout). A per-workspace layout
-- saved by `omarchy hyprland workspace layout toggle` still applies to its workspace.
o.workspace_mode({ default = "dwindle" })

-- Add any other personal Hyprland configuration below.
-- o.window("qemu", { workspace = "5" })

-- imv: stock Omarchy tags it +floating-window (875x600, centered). That is why
-- wallpapers open postage-stamp sized. Strip the tag so the float/size rules
-- miss, then fullscreen on the monitor. Last matching rule wins.
o.window("^imv$", { tag = "-floating-window" })
o.window("^imv$", { tile = true })
o.window("^imv$", { fullscreen = true })

-- Omarchy Phone. Super+Shift+H mirrors the phone.
-- pcall: a machine without hypr/phone.lua still loads this config.
pcall(function() require("hypr.phone") end)
