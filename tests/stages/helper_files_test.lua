-- The level helper's regular file work runs on its own thread, not the game thread (helper 1.3.2, 2026-12-01).
-- On the owner's PC with the game and OBS running, a one-line write and rename took 50-100 ms at the tail and a stat
-- up to 69 ms; 1.3.1 did two writes and five stats a second at game-thread safe points in every map. The helper now
-- rewrites an unchanged stages-helper.txt only every Heartbeat, so the Lua's quiet limit must leave room for that.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("a")
    file:close()
    return (text:gsub("\r\n", "\n"))
end
local glue = read(SCRIPTS .. "/../../../components/stages/native/src/helper_glue.cpp")
local generated = read(SCRIPTS .. "/../../../components/stages/native/src/main.cpp")
local game = read(SCRIPTS .. "/stages/game.lua")
local component_game = read(SCRIPTS .. "/../../../components/stages/ue4ss/SimulatorStages/Scripts/game.lua")

local function body(text, signature)
    local start = assert(text:find(signature, 1, true), signature)
    local stop = assert(text:find("\n    }\n", start, true), signature .. " end")
    return text:sub(start, stop)
end

-- main.cpp is generated from helper_glue.cpp: it must carry the same Files thread and the same Intake.
assert(generated:find("namespace Files", 1, true) and generated:find("Files::Stop()", 1, true), "main.cpp regenerated")
assert(body(generated, "void Intake(ULONGLONG now)") == body(glue, "void Intake(ULONGLONG now)"), "main.cpp: same Intake")
assert(body(generated, "namespace Files") == body(glue, "namespace Files"), "main.cpp: same Files thread")

-- Game-thread functions: no file calls in the regular work.
for _, signature in ipairs({ "void Beat(ULONGLONG now,bool loading)",
                             "void Ack(const std::wstring& name,const std::string& result)" }) do
    local text = body(glue, signature)
    for _, call in ipairs({ "ofstream", "ifstream", "filesystem::exists", "filesystem::rename", "filesystem::remove",
                            "last_write_time" }) do
        assert(not text:find(call, 1, true), signature .. " calls " .. call)
    end
end
-- Requests (fix of 1.3.2, 2026-12-01): the Lua rewrites stages-request.txt on the game thread (read, append, rename
-- over), so the file must be taken on the game thread too, or a take landing inside the Lua's rewrite serves the lines
-- it had read twice (see request_protocol_test.lua). Files' thread only looks whether the file is there.
local intake = body(glue, "void Intake(ULONGLONG now)")
local first_file_call = intake:find("std::filesystem::", 1, true)
local seen_check = intake:find("if(!Files::requestSeen.load(", 1, true)
assert(seen_check and first_file_call and seen_check < first_file_call, "Intake: one atomic load before any file call")
assert(intake:find("Files::requestSeen.store(false", 1, true) < intake:find("filesystem::rename(request,taken", 1, true),
    "Intake clears the flag before it takes the file, so a file written after the take is seen again")
assert(intake:find("filesystem::rename(request,taken", 1, true), "the game thread takes the requests")
assert(intake:find("refused\\tbad_number", 1, true) and intake:find("refused\\tbad_request", 1, true)
    and intake:find("refused\\tqueue_full", 1, true), "Intake keeps the refusal acks")
-- A request's time starts when the game thread takes it, as before (MaxDefer counts serving time only).
assert(intake:find("r.at=now;", 1, true), "Intake stamps the request")
assert(body(glue, "void AtSafePoint("):find("if(verified){\n                Intake(now);", 1, true),
    "Intake runs only at a game-thread safe point with the checks passed")
assert(not glue:find("ReadRequests", 1, true) and not glue:find("anyTaken", 1, true), "no request reading off the game thread")
local look = assert(glue:match("void LookForRequests%(%)(.-)\n        }\n"), "LookForRequests")
assert(look:find("filesystem::exists(Shared(\"stages-request.txt\")", 1, true), "Files looks for the request file")
for _, call in ipairs({ "rename", "remove", "ifstream", "ofstream" }) do
    assert(not look:find(call, 1, true), "LookForRequests " .. call)
end

-- The thread: heap object, stop flag, joined by the mod's destructor; only new samples are written.
local files = body(glue, "namespace Files")
assert(files:find("std::thread* worker=nullptr;", 1, true), "worker on the heap")
assert(files:find("worker=new std::thread(Loop);", 1, true), "started on the heap")
assert(not files:find(".detach()", 1, true), "never detached")
assert(files:find("seq==writtenSeq) continue;", 1, true), "only a new sample is written")
assert(files:find("body==written && now-wroteAt<Heartbeat", 1, true), "unchanged: heartbeat only")
assert(glue:find("~SimulatorStagesHelper() override { Files::Stop(); }", 1, true), "destructor stops the thread")
assert(glue:find("Files::Start();", 1, true) < glue:find("RegisterProcessEventPreCallback", 1, true), "started first")

-- The Lua's limit leaves room for a heartbeat, a late poll and a whole-second clock.
local heartbeat_ms = tonumber(files:match("constexpr ULONGLONG Heartbeat=(%d+);"))
assert(heartbeat_ms and heartbeat_ms >= 2000 and heartbeat_ms <= 5000, "heartbeat 2-5 s")
for name, text in pairs({ integrated = game, component = component_game }) do
    local limit = tonumber(text:match("local HELPER_QUIET_LIMIT = (%d+)"))
    assert(limit and limit >= heartbeat_ms / 1000 * 2 + 1, name .. ": quiet limit too short for the heartbeat")
    assert(text:find("now - helper.changed_at <= HELPER_QUIET_LIMIT", 1, true), name .. ": can_stream uses the limit")
end
