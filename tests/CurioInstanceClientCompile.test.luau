local fs, luau = require("@lune/fs"), require("@lune/luau")
assert(luau.load(fs.readFile("src/client/CurioInstanceClient.client.luau")))
print("Instance client compiled")
