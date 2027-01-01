#!/usr/bin/env python3
"""Generate candidate clients that display only server-confirmed price views."""
import argparse,difflib
from pathlib import Path
root=Path(__file__).resolve().parent.parent
out=root/'src/server/sprint6/versioned'
def once(s,a,b):
 if s.count(a)!=1:raise ValueError('anchor '+a[:110])
 return s.replace(a,b,1)
def legacy():
 s=(root/'src/server/sprint6/product/Legacy.client.luau').read_text()
 a='local Rules = require(ReplicatedStorage:WaitForChild("CurioRules"))'
 b='local Rules = table.clone(require(ReplicatedStorage:WaitForChild("CurioRules")))'
 s=once(s,a,b)
 a='local figma = {layout = require(ReplicatedStorage:WaitForChild("CurioFigmaLayout")), mode = false}'
 b=a+'\nfigma.priceView = require(script.Parent:WaitForChild("Sprint6PriceView"))\nfigma.confirmedCurrent, figma.confirmedPending = nil, {}\nfunction Rules.priceInfo(_state) return figma.priceView.info(figma.confirmedCurrent) end'
 s=once(s,a,b)
 a='\tif result.state then state = result.state end\n'
 s=once(s,a,a+'\tif result.state then confirmedCurrent, confirmedPending = PriceView.read(result) end\n')
 s=once(s,'string.format("%+d", prices.mark) .. "코인 · 자국 공개 " .. string.format("%+d", prices.repair) .. "코인\\n','PriceView.effect(prices.mark) .. " · 자국 공개 " .. PriceView.effect(prices.repair) .. "\\n')
 s=once(s,'string.format("%+d", prices.mark)', 'PriceView.effect(prices.mark)')
 s=once(s,'string.format("%+d", prices.repair)', 'PriceView.effect(prices.repair)')
 s=once(s,'node.Text = text .. " · " .. string.format("%+d", effect) .. "코인"', 'node.Text = text .. " · " .. PriceView.effect(effect)')
 s=once(s,'function() invoke("offer", offer) end, true)', 'function() if confirmedCurrent then invoke("offer", offer) end end, true)')
 s=once(s,'function() invoke("counterAccept") end, true)', 'function() if confirmedCurrent then invoke("counterAccept") end end, true)')
 s=once(s,'offerButton:SetAttribute("Unavailable", quotaBlocked() and true or nil)', 'offerButton:SetAttribute("Unavailable", (quotaBlocked() or not confirmedCurrent) and true or nil)')
 s=once(s,'accept:SetAttribute("Unavailable", state.money < state.counter or quotaBlocked())', 'accept:SetAttribute("Unavailable", state.money < state.counter or quotaBlocked() or not confirmedCurrent)')
 a='''		button("SellGeneral", "손님에게 팔기\\n350코인", function() invoke("sell", "general") end)
		button("SellCollector", "수집가에게 팔기\\n500코인", function() invoke("sell", "collector") end, true)'''
 b='''		local general = button("SellGeneral", PriceView.saleLabel("손님에게 팔기", confirmedCurrent, "general"), function() if confirmedCurrent then invoke("sell", "general") end end)
		local collector = button("SellCollector", PriceView.saleLabel("수집가에게 팔기", confirmedCurrent, "collector"), function() if confirmedCurrent then invoke("sell", "collector") end end, true)
		general:SetAttribute("Unavailable", not confirmedCurrent and true or nil)
		collector:SetAttribute("Unavailable", not confirmedCurrent and true or nil)'''
 s=once(s,a,b)
 a='''                    b.Name,b.Text,b.Size=choice[2],choice[1],UDim2.new(1,-8,0,44)'''
 b='''                    local priceKind=choice[2]=='pendingSellGeneral' and 'general' or choice[2]=='pendingSellCollector' and 'collector' or nil
                    local price=confirmedPending[id]
                    b.Name,b.Text,b.Size=choice[2],priceKind and PriceView.saleLabel(choice[1],price,priceKind) or choice[1],UDim2.new(1,-8,0,44)'''
 s=once(s,a,b)
 s=once(s,'b:SetAttribute("Unavailable",not record.ready and true or nil)', 'b:SetAttribute("Unavailable",(not record.ready or (priceKind and not price)) and true or nil)')
 s=once(s,'b.Activated:Connect(function() if record.ready then choose(choice[2],id) end end)', 'b.Activated:Connect(function() if record.ready and (not priceKind or price) then choose(choice[2],id) end end)')
 a='-- Private pending purchases; IDs are sent back only to the owning server session.'
 b='''-- Keep the entry-side controls clear of the customer line on compact landscape screens.
figma.layoutEntryAuxiliary = function()
    local size=viewportMeasure.AbsoluteSize
    local opposite = not stage.Visible and size.X >= 320 and size.X <= 800 and size.Y <= 500 and size.X > size.Y
    local exhibitionOpen = opposite and figma.exhibitionPanel and figma.exhibitionPanel.Visible
    if figma.pendingOpen then
        -- Clear both compact exhibition-opener positions (ending at 65 or 104).
        figma.pendingOpen.Position = opposite and UDim2.new(1,-124,0,110) or UDim2.fromOffset(8,62)
        local show = #(figma.pendingRecords or {}) > 0 and not figma.carryActive and not exhibitionOpen
        if figma.pendingOpen.Visible ~= show then figma.pendingOpen.Visible = show end
        if exhibitionOpen and GuiService.SelectedObject == figma.pendingOpen then GuiService.SelectedObject = figma.exhibitionOpen end
    end
    if figma.deleteOpen then
        -- The translated customer line can grow: stay below its measured height.
        local below = math.max(110, intro.Position.Y.Offset + math.max(42,intro.Size.Y.Offset) + 8)
        figma.deleteOpen.Position = opposite and UDim2.fromOffset(8,below) or UDim2.fromOffset(8,110)
        local show = not stage.Visible and not exhibitionOpen
        if figma.deleteOpen.Visible ~= show then figma.deleteOpen.Visible = show end
        if exhibitionOpen and GuiService.SelectedObject == figma.deleteOpen then GuiService.SelectedObject = figma.exhibitionOpen end
    end
end
figma.bindAuxiliaryExhibition = function()
    local panel=figma.exhibitionPanel
    if panel and figma.auxiliaryExhibition ~= panel then
        figma.auxiliaryExhibition=panel
        panel:GetPropertyChangedSignal("Visible"):Connect(figma.layoutEntryAuxiliary)
    end
    figma.layoutEntryAuxiliary()
end
viewportMeasure:GetPropertyChangedSignal("AbsoluteSize"):Connect(figma.layoutEntryAuxiliary)
intro:GetPropertyChangedSignal("Size"):Connect(figma.layoutEntryAuxiliary)
stage:GetPropertyChangedSignal("Visible"):Connect(figma.layoutEntryAuxiliary)
figma.bindAuxiliaryExhibition()
-- Private pending purchases; IDs are sent back only to the owning server session.'''
 s=once(s,a,b)
 s=once(s,'    figma.pendingOpen, figma.pendingPanel = open, panel\n','    figma.pendingOpen, figma.pendingPanel = open, panel\n    figma.layoutEntryAuxiliary()\n')
 s=once(s,'    figma.exhibitionOpen, figma.exhibitionPanel = open, panel\n','    figma.exhibitionOpen, figma.exhibitionPanel = open, panel\n    if figma.bindAuxiliaryExhibition then figma.bindAuxiliaryExhibition() end\n')
 s=once(s,'        if #records == 0 or figma.carryActive then panel.Visible=false end\n','        if #records == 0 or figma.carryActive then panel.Visible=false end\n        figma.layoutEntryAuxiliary()\n')
 s=once(s,'    open.ZIndex,open.Parent=40,gui\n    local pane=Instance.new("ScrollingFrame")', '    open.ZIndex,open.Parent=40,gui\n    figma.deleteOpen=open\n    figma.layoutEntryAuxiliary()\n    local pane=Instance.new("ScrollingFrame")')
 s=once(s,'        open.Visible = not stage.Visible\n    end\n    stage:GetPropertyChangedSignal("Visible"):Connect(syncDeleteVisibility)', '        open.Visible = not stage.Visible\n        figma.layoutEntryAuxiliary()\n    end\n    stage:GetPropertyChangedSignal("Visible"):Connect(syncDeleteVisibility)')
 import re
 s=re.sub(r'(?<![\w.])PriceView\b', 'figma.priceView', s)
 s=re.sub(r'(?<![\w.])confirmedCurrent\b', 'figma.confirmedCurrent', s)
 s=re.sub(r'(?<![\w.])confirmedPending\b', 'figma.confirmedPending', s)
 return s
def lantern():
 s=(root/'src/server/sprint6/product/Lantern.client.luau').read_text()
 a='local trade, pending, locked, handedOff = nil, false, false, false'
 b='''local PriceView = require(script.Parent:WaitForChild("Sprint6PriceView"))
local confirmedCurrent, confirmedPending = nil, {}
local pendingRecords = {}
local trade, pending, locked, handedOff = nil, false, false, false'''
 s=once(s,a,b)
 s=once(s,'    trade = result.state\n','    trade = result.state\n    confirmedCurrent, confirmedPending = PriceView.read(result)\n    pendingRecords = type(result.pending)=="table" and result.pending or {}\n')
 s=once(s,'local prompt = label("", 36)','local priceStatus = label("가격 확인 안 됨", 0)\npriceStatus.TextScaled = false\npriceStatus.TextSize = 16\npriceStatus.AutomaticSize = Enum.AutomaticSize.Y\nlocal pendingPriceText = label("", 0)\npendingPriceText.TextScaled = false\npendingPriceText.TextSize = 16\npendingPriceText.AutomaticSize = Enum.AutomaticSize.Y\nlocal function fitPriceWidth()\n    local fraction = panel.AbsoluteSize.X < 400 and 0.40 or 0.55\n    priceStatus.Size = UDim2.new(fraction, 0, 0, 0)\n    pendingPriceText.Size = UDim2.new(fraction, 0, 0, 0)\nend\npanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPriceWidth)\nfitPriceWidth()\nlocal prompt = label("", 36)')
 s=once(s,'local one, two\nrefresh = function()','local one, two, lowOffer, fullOffer, generalSale, collectorSale, counterAccept\nrefresh = function()')
 a='''refresh = function()
    local clue = state.open'''
 b='''refresh = function()
    local price = confirmedCurrent
    priceStatus.Text = price and ("희망 "..price.expected.."코인\\n일반 "..price.general.."코인\\n수집가 "..price.collector.."코인") or "가격 확인 안 됨"
    local pendingLines={}
    for _,record in ipairs(pendingRecords) do
        local old=confirmedPending[record.id]
        local item=type(record.trade)=="table" and record.trade.itemId
        local itemName=item=="paperLantern" and "종이 등" or item=="pocketWatch" and "회중시계" or item=="musicBox" and "오르골" or "종류 확인 안 됨"
        table.insert(pendingLines,old and (itemName.."\\n일반 "..old.general.."코인\\n수집가 "..old.collector.."코인") or (itemName.."\\n가격 확인 안 됨"))
    end
    pendingPriceText.Text=table.concat(pendingLines,"\\n")
    if lowOffer and fullOffer and generalSale and collectorSale and counterAccept then
        lowOffer.Text=price and (math.floor(price.expected*0.9+0.5).."코인 제안") or "제안 가격 확인 안 됨"
        fullOffer.Text=price and (price.expected.."코인 제안") or "제안 가격 확인 안 됨"
        generalSale.Text=PriceView.saleLabel("일반 손님에게 판매",price,"general")
        collectorSale.Text=PriceView.saleLabel("수집가에게 판매",price,"collector")
        for _,node in {lowOffer,fullOffer,generalSale,collectorSale,counterAccept} do node.Active=price~=nil; node.Selectable=price~=nil end
    end
    local clue = state.open'''
 s=once(s,a,b)
 s=once(s,'button("시험 제안 300", function() invoke("offer", 300) end)', 'lowOffer=button("제안 가격 확인 안 됨", function() if confirmedCurrent then invoke("offer",math.floor(confirmedCurrent.expected*0.9+0.5)) end end)')
 s=once(s,'button("시험 제안 350", function() invoke("offer", 350) end)', 'fullOffer=button("제안 가격 확인 안 됨", function() if confirmedCurrent then invoke("offer",confirmedCurrent.expected) end end)')
 s=once(s,'button("역제안 수락", function() invoke("counterAccept") end)', 'counterAccept=button("역제안 수락", function() if confirmedCurrent then invoke("counterAccept") end end)')
 s=once(s,'button("일반 손님에게 판매", function() invoke("sell", "general") end)', 'generalSale=button("일반 손님에게 판매", function() if confirmedCurrent then invoke("sell", "general") end end)')
 s=once(s,'button("수집가에게 판매", function() invoke("sell", "collector") end)', 'collectorSale=button("수집가에게 판매", function() if confirmedCurrent then invoke("sell", "collector") end end)')
 return s
p=argparse.ArgumentParser();p.add_argument('--check',action='store_true');args=p.parse_args()
for name,fn in [('Legacy',legacy),('Lantern',lantern)]:
 path=out/('Versioned'+name+'.client.luau');content=fn()
 if args.check:
  old=path.read_text() if path.exists() else ''
  if old!=content:
   print(''.join(difflib.unified_diff(old.splitlines(True),content.splitlines(True))))
   raise SystemExit('versioned client stale')
 else:path.write_text(content)
if args.check: print('Versioned product clients match reviewed inputs')
