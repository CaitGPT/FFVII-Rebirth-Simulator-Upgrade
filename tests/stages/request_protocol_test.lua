-- The request file protocol between the Lua writer (game.lua's request) and the level helper's take (rename to
-- .taken, read every line, remove). Review of helper 1.3.2 (2026-12-01): the Lua appends by read, write .tmp, remove,
-- rename over. When the helper took the file from its own thread, a take could land between the Lua's read and its
-- rename; the Lua then put the lines already taken back, and the helper served them twice (a duplicated load leaves a
-- level loaded after the visit, or reads as refused and holds the black screen). The fix takes the file on the game
-- thread (Intake), where the Lua also runs, so a take can only fall between two whole requests.
--
-- This runs the real request() from both copies of game.lua against an in-memory file system, with a model of the
-- helper's take. It cannot run the C++ helper, its threads or Windows' rename; helper_files_test.lua checks that the
-- take is in Intake, at a game-thread safe point, and that Files' thread only looks whether the file is there.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("a")
    file:close()
    return (text:gsub("\r\n", "\n"))
end

-- A file system of whole strings; `between` (if set) runs after each file operation the writer makes.
local function new_fs()
    local fs = { files = {}, between = nil }
    local function step(what) if fs.between then fs.between(what) end end
    local function open(path, mode)
        if mode:sub(1, 1) == "r" then
            if fs.files[path] == nil then return nil end
            local text = fs.files[path]
            return { read = function() return text end, close = function() step("read " .. path) end,
                     lines = function() return text:gmatch("([^\n]*)\n") end }
        end
        local buffer = {}
        return { write = function(_, s) buffer[#buffer + 1] = s end,
                 close = function() fs.files[path] = table.concat(buffer); step("wrote " .. path) end }
    end
    fs.io = { open = open }
    fs.os = {
        remove = function(path)
            local had = fs.files[path] ~= nil
            fs.files[path] = nil
            step("removed " .. path)
            return had or nil
        end,
        rename = function(from, to)
            if fs.files[from] == nil then return nil end
            fs.files[to], fs.files[from] = fs.files[from], nil
            step("renamed " .. from)
            return true
        end,
    }
    return fs
end

-- game.lua's request(), loaded on its own with the fake io and os.
local function writer(game_path, fs)
    local source = read(game_path)
    local chunk = assert(source:match("\n(local function request%(line%)\n.-\nend)\n"), "request() in " .. game_path)
    local env = { io = fs.io, os = fs.os, MOD_DIR = "mod/", string = string }
    return assert(load(chunk .. "\nreturn request", "=request", "t", env))()
end

-- The helper's take, as Intake does it: rename to .taken (a failed rename takes nothing), read, remove.
local function take(fs, served)
    local files = fs.files
    if files["mod/stages-request.txt"] == nil then return end
    files["mod/stages-request.taken"], files["mod/stages-request.txt"] = files["mod/stages-request.txt"], nil
    for line in files["mod/stages-request.taken"]:gmatch("([^\n]*)\n") do served[#served + 1] = line end
    files["mod/stages-request.taken"] = nil
end

local function check_once(served, count, label)
    local seen = {}
    for _, line in ipairs(served) do
        assert(not seen[line], label .. ": served twice: " .. line)
        seen[line] = true
    end
    assert(#served == count, label .. ": served " .. #served .. " of " .. count)
end

local copies = {
    integrated = SCRIPTS .. "/stages/game.lua",
    component = SCRIPTS .. "/../../../components/stages/ue4ss/SimulatorStages/Scripts/game.lua",
}
local BURST = 48   -- course_confirmed sends up to 48 load requests in one loop
for label, path in pairs(copies) do
    -- 1. The fix: takes only between whole requests (game thread), at every possible spacing. Each line once.
    for every = 1, BURST + 1 do
        local fs = new_fs()
        local request = writer(path, fs)
        local served = {}
        for i = 1, BURST do
            assert(request("load\tSimStage_" .. i .. "\t/Game/Level/X\t0\t0\t0\t0"), "request written")
            if i % every == 0 then take(fs, served) end
        end
        take(fs, served)
        check_once(served, BURST, label .. " between requests, every " .. every)
        assert(fs.files["mod/stages-request.txt"] == nil and fs.files["mod/stages-request.txt.tmp"] == nil, "nothing left")
    end

    -- 2. The 1.3.2 race, to show the model catches it: a take inside request(), after the Lua has read the file and
    -- before its rename over it, serves the lines it read twice. At every point inside a request after the read.
    local caught = 0
    for _, point in ipairs({ "read mod/stages-request.txt", "wrote mod/stages-request.txt.tmp",
                             "removed mod/stages-request.txt" }) do
        local fs = new_fs()
        local request = writer(path, fs)
        local served = {}
        for i = 1, 3 do assert(request("load\tSimStage_" .. i .. "\t/Game/Level/X\t0\t0\t0\t0")) end
        local fired = false
        fs.between = function(what)
            if not fired and what == point then fired = true; take(fs, served) end
        end
        request("load\tSimStage_4\t/Game/Level/X\t0\t0\t0\t0")
        fs.between = nil
        take(fs, served)
        assert(fired, point .. " reached")
        if not pcall(check_once, served, 4, "") then caught = caught + 1 end
    end
    -- A take after the read and before the remove duplicates; one after the remove finds no file (nothing taken).
    assert(caught == 2, label .. ": the model shows the 1.3.2 race at both points, got " .. caught)
end
