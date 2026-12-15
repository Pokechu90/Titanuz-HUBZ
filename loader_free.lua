-- Free Edition entry point (Insta Kill disabled): cache-busted on every run.
local nonce = tostring(os.time()) .. "-" .. tostring(math.random(100000, 999999))
local url = "https://raw.githubusercontent.com/Pokechu90/Titanuz-HUBZ/refs/heads/main/main_free.lua?cache=" .. nonce
local source = game:HttpGet(url)
assert(type(source) == "string" and source ~= "", "Titanus Free download returned no script")
local run, err = loadstring(source, "@Titanus/main_free.lua")
assert(run, "Titanus Free compile failed: " .. tostring(err))
return run()
