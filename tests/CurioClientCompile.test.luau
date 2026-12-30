local fs = require("@lune/fs")
local luau = require("@lune/luau")
assert(luau.load(fs.readFile("src/client/CurioClient.client.luau")))
print("Client compiled")
