-- Exercises classic SuperBLT's actual updater against Henchmen's metadata format.
-- Usage: lua tools/test_autoupdate_compat.lua /path/to/BLTUpdate.lua /path/to/BLTDownloadManager.lua
-- Game HTTP, JSON decoding, UI animation, and disk operations are mocked.
local update_file, download_file = assert(arg[1], "BLTUpdate.lua path required"), assert(arg[2], "BLTDownloadManager.lua path required")
blt_class = function() return {} end
BLT = { Log = function() end }
LogLevel = { INFO = 1, WARN = 2, ERROR = 3 }
string.is_nil_or_empty = function(s) return not s or s == "" end
local repository = arg[3] or "Henchmen"
local host = "https://raw.githubusercontent.com/Jamemes/" .. repository .. "/meta/meta.json"
local server = {
  ident = "henchmen",
  version = "0.10.23-alpha",
  download_url = "https://raw.githubusercontent.com/Jamemes/" .. repository .. "/TESTSHA/dist/Henchmen-0.10.23-alpha.zip",
  patchnotes_url = "https://github.com/Jamemes/" .. repository .. "/blob/main/CHANGELOG.md"
}
local installed_version = "0.10.23-alpha"
json = { decode = function(raw)
  if raw == "META" then return { server } end
  if raw == "MOD" then return { version = installed_version } end
end }
dohttpreq = function(url, cb)
  assert(url == host)
  cb("META", 1, { querySucceeded = true })
end
dofile(update_file)
dofile(download_file)
local mod = {
  version = "0.10.22-alpha",
  GetName = function() return "Henchmen" end,
  GetDir = function() return "mods/" end,
  GetId = function() return "MyCustomInstallFolder" end
}
local update = setmetatable({}, { __index = BLTUpdate })
assert(update:init(mod, { identifier = "henchmen", host = { meta = host } }))
update:CheckForUpdates(function(_, needed, err) assert(needed and not err) end)
assert(update:RequiresUpdate())
assert(update:GetDownloadURL() == server.download_url)
assert(update:GetPatchNotes() == server.patchnotes_url)
assert(update:GetServerVersion() == "0.10.23-alpha" and update:UsesHash() == false)
mod.version = server.version
update:CheckForUpdates(function(_, needed, err) assert(not needed and not err) end)
assert(not update:RequiresUpdate())
server.ident = "wrong"
update:CheckForUpdates(function(_, needed, err) assert(not needed and err) end)
server.ident = "henchmen"
print("PASS updater: alpha update detection, equal version, ID mismatch, URL preference")

local deletes, moves = {}, {}
Application = { nice_path = function(_, path) return path end }
BLTModManager = { Constants = { DownloadsDirectory = function() return "mods/downloads/" end } }
local panel = { animate = function(_, fn)
  local co = coroutine.create(fn)
  while coroutine.status(co) ~= "dead" do
    local ok, err = coroutine.resume(co)
    assert(ok, err)
  end
end }
panel.panel = function() return panel end
managers = { gui_data = { create_fullscreen_workspace = function() return panel end } }
unzip = function(src, dest)
  assert(src == "mods/downloads/henchmen.zip" and dest == "mods/downloads/17")
end
file = {
  GetDirectories = function(path) assert(path == "mods/downloads/17"); return { "Henchmen" } end,
  FileExists = function(path) assert(path == "mods/downloads/17/Henchmen/mod.txt"); return true end,
  DirectoryExists = function(path) assert(path == "mods/MyCustomInstallFolder"); return true end,
  MoveDirectory = function(from, to) table.insert(moves, { from, to }); return true end
}
io.open = function(path, mode)
  if mode == "r" then
    assert(path == "mods/downloads/17/Henchmen/mod.txt")
    return { read = function() return "MOD" end, close = function() end }
  else
    assert(path == "mods/downloads/henchmen.zip")
    return { write = function() end, close = function() end }
  end
end
io.remove_directory_and_files = function(path) table.insert(deletes, path); return true end
os.remove = function() end
local function attempt(version)
  installed_version = version
  local download = { update = update, http_id = 17, state = "waiting" }
  local manager = setmetatable({ _downloads = { download } }, { __index = BLTDownloadManager })
  manager:clbk_download_finished("ZIP", 17, { querySucceeded = true })
  return download.state
end
assert(attempt("0.10.23-alpha") == "complete")
assert(#moves == 1 and moves[1][1] == "mods/downloads/17/Henchmen" and moves[1][2] == "mods/MyCustomInstallFolder")
assert(deletes[1] == "mods/MyCustomInstallFolder")
deletes, moves = {}, {}
assert(attempt("0.10.22-alpha") == "failed" and #moves == 0 and #deletes == 1 and deletes[1] == "mods/downloads/17")
print("PASS download manager: correct version updates renamed folder, mismatched version leaves old install untouched")
