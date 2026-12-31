"""Shared transforms for isolated synthetic inventory guards, never production."""
import importlib.util
from pathlib import Path

ROOT=Path(__file__).resolve().parent.parent
spec=importlib.util.spec_from_file_location('price_guard',ROOT/'scripts/build-sprint6-versioned-guard.py')
guard=importlib.util.module_from_spec(spec);spec.loader.exec_module(guard)
HEADER=guard.HEADER

def server_source(source,fixture):
    if ']==]' in fixture:raise ValueError('invalid fixture delimiter')
    source=guard.server_source(source,350)
    source=guard.once(source,
        'versions=function() return {fixture={base=350,mark=20,repair=-20,general=350,collector=500}} end,',
        'versions=function() return {fixture={base=350,mark=20,repair=-20,general=350,collector=500},v350={base=350,mark=20,repair=-20,general=350,collector=500},v400={base=400,mark=20,repair=-20,general=420,collector=600}} end,')
    source=guard.once(source,'nextItem=function() return nil end','nextItem=function(s) if s.itemId=="musicBox" then return "paperLantern" elseif s.itemId=="paperLantern" then return "teaCup" end return nil end')
    a=source.index('local memory = {}\n')
    b=source.index('local function loadPlayer(player)',a)
    block='''local memory = {}
local fixtureJson = [==['''+fixture+''']==]
local function memoryRead(key)
 if memory[key] == nil then memory[key]=HttpService:JSONDecode(fixtureJson) end
 return copy(memory[key])
end
local function memoryWrite(key, callback)
 local value=callback(copy(memory[key]))
 if value then memory[key]=copy(value) end
end
'''
    source=source[:a]+block+source[b:]
    if 'DataStore' in source:raise ValueError('storage access remains')
    return source
