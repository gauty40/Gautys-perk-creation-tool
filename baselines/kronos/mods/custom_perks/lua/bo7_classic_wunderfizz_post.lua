

local previous = rawget(_G, "BO7ClassicFizz")
if previous then previous.enabled = false end
local S = { enabled = true, menus = setmetatable({}, { __mode = "k" }) }
rawset(_G, "BO7ClassicFizz", S)

local GOLD, WHITE, GREY, RED, DARK = 0xf5c328, 0xffffff, 0x9a9aa6, 0xff4a4a, 0x101018

local CX, CY, ICON, STEP, HALF = 310, 600, 110, 130, 250
local SPIN_MS, HOLD_MS, TICK_MS, POOL = 2100, 1400, 16, 7
local TICK_SOUND, LAND_SOUND = "evt_zm_safe_dial_turn", "uin_zm_sat_powerup_splash"

local H = rawget(_G, "xhash")
local function hk(name)
    if type(H) ~= "function" then return nil end
    local ok, v = pcall(H, name)
    return ok and v or nil
end
local function get(t, k)
    if t == nil then return nil end
    local ok, v = pcall(function() return t[k] end)
    if ok and v ~= nil then return v end
    local h = hk(k)
    if h == nil then return nil end
    ok, v = pcall(function() return t[h] end)
    return ok and v or nil
end
local function method(el, name, ...)
    local f = get(el, name)
    if type(f) == "function" then return pcall(f, el, ...) end
    return false
end
local function isName(v, name) return v == name or (v ~= nil and v == hk(name)) end

local function landingIndex(targetIndex, count)
    local laps = math.max(1, math.ceil(24 / count))
    return (targetIndex - 1) + count * laps
end
local function stripItem(j, count) return j % count + 1 end
local function ease(x) return 1 - (1 - x) ^ 3 end
do
    local J = landingIndex(3, 10)
    assert(J == 32 and stripItem(J, 10) == 3, "lands on the target")
    assert(stripItem(landingIndex(1, 40), 40) == 1 and landingIndex(1, 40) >= 24, "long list still travels")
    assert(stripItem(-2, 10) == 9 and ease(0) == 0 and ease(1) == 1, "strip wraps, ease ends")
end

local function now()
    local f = get(rawget(_G, "Engine"), "GetMilliseconds")
    if type(f) == "function" then
        local ok, v = pcall(f)
        if ok and type(v) == "number" then return v end
    end
    S.fakeClock = (S.fakeClock or 0) + TICK_MS
    return S.fakeClock
end
local function sound(alias)
    local f = get(rawget(_G, "Engine"), "PlaySound")
    if type(f) == "function" then pcall(f, alias) end
end
local function notifyServer(channel, value)
    local f = get(rawget(_G, "Engine"), "NotifyServer")
    if type(f) == "function" then pcall(f, channel, value) end
end
local function setting(name)
    local p = rawget(_G, "BO7PerkPersist")
    if type(p) == "table" and p.enabled and type(p.has) == "function" and p.has(name) then
        local ok, v = pcall(p.get, name)
        if ok and v ~= nil then return tostring(v) end
    end
    local getter = get(rawget(_G, "Dvar"), "GetDvarString")
    local hashDvar = rawget(_G, "xhashdvar") or get(rawget(_G, "CLUA"), "PushXHashDvar")
    if type(getter) ~= "function" or type(hashDvar) ~= "function" then return nil end
    local ok, v = pcall(function() return getter(hashDvar(name)) end)
    return ok and v ~= nil and tostring(v) or nil
end

local function classicOn() local v = setting("bo7_cp_classic_wunderfizz"); return v == "1" or v == "2" end
local function machineLook() return setting("bo7_cp_classic_wunderfizz") == "2" end

local materials = {}
local function material(image)
    if image == nil then return nil end
    if materials[image] ~= nil then return materials[image] or nil end
    local register, m = rawget(_G, "RegisterMaterial"), nil
    if type(register) == "function" then
        local ok, v = pcall(register, image)
        if ok then m = v end
        local hash = rawget(_G, "xhashasset") or get(rawget(_G, "CLUA"), "PushXHashAsset")
        if not m and type(image) == "string" and type(hash) == "function" then
            ok, v = pcall(function() return register(hash(image)) end)
            if ok then m = v end
        end
    end
    materials[image] = m or false
    return m
end
local function localize(text)
    if text == nil then return "" end
    local f = get(rawget(_G, "Engine"), "Localize")
    if type(f) == "function" then
        local ok, v = pcall(f, text)
        if ok and type(v) == "string" and v ~= "" then return v end
    end
    return type(text) == "string" and text or ""
end

local function box(parent, rgb, alpha, l, t, r, b)
    local e = LUI.UIImage.new()
    e:SetRGB(rgb)
    e:SetAlpha(alpha)
    e:SetAnchorsAndPosition(0, 1, 0, 1, l, r, t, b)
    parent:addElement(e)
    return e
end
local function label(parent, t, b, size, text, rgb)
    local e = LUI.UIText.new()
    e:SetAnchorsAndPosition(0, 1, 0, 1, CX - HALF, CX + HALF, t, b)
    local font = get(rawget(_G, "FONT_HANDLE"), "PrimaryBold")
    if font then pcall(function() e:SetFont(font) end) end
    pcall(function() e:SetFontSize(size * (rawget(_G, "_PT") or 1)) end)
    pcall(function() e:SetAlignment(LUI.Alignment.Center) end)
    pcall(function() e:SetWordWrap(false) end)
    e:SetRGB(rgb or WHITE)
    e:setText(text or "")
    parent:addElement(e)
    return e
end

local NATIVE_HIDE = { "UpgradeItemInfo" }
local MACHINE_HIDE = { "UpgradeItemInfo", "panelbacker", "gridbackground", "ButtonHelperBar" }
local function hideNative(menu, machine)
    local grid = get(menu, "perkgridlayout")
    if grid then
        method(grid, "SetAlpha", 0)
        method(grid, "SetNumChildren", 0)
        method(grid, "SetShouldFocus", false)
        method(grid, "setHandleMouse", false)
    end
    for _, n in ipairs(machine and MACHINE_HIDE or NATIVE_HIDE) do method(get(menu, n), "SetAlpha", 0) end
end
local function showNative(menu)
    method(get(menu, "perkgridlayout"), "SetAlpha", 1)
    for _, n in ipairs(MACHINE_HIDE) do method(get(menu, n), "SetAlpha", 1) end
end


local function perkItems(menu, controller)
    local PMU = rawget(_G, "PurchaseMenuUtils")
    local tab = get(menu, "_tabdata")
    if type(tab) ~= "table" then return nil end
    local visibility = get(PMU, "updatetabitemvisibility")
    if type(visibility) == "function" then pcall(visibility, controller, tab) end
    local countFn, itemFn = get(PMU, "gettabitemvisibilitycount"), get(PMU, "getitemdata")
    if type(countFn) ~= "function" or type(itemFn) ~= "function" then return nil end
    local okC, count = pcall(countFn, tab)
    if not okC or type(count) ~= "number" or count < 1 then return nil end
    local all = {}
    for i = 1, count do
        local ok, item = pcall(itemFn, tab, i)
        if ok and type(item) == "table" and get(item, "image") ~= nil and get(item, "menuitemindex") ~= nil then all[#all + 1] = item end
    end
    return all, tab
end
local function canLandOn(item, tab, controller)
    local has = get(rawget(_G, "ZMPERK"), "HasPerk")
    if type(has) == "function" then
        local ok, owned = pcall(has, controller, get(item, "itemref"))
        if ok and owned then return false end
    end
    local pricing = get(rawget(_G, "PurchaseMenuUtils"), "updateitempricing")
    if type(pricing) == "function" then pcall(pricing, controller, item, tab) end
    return get(item, "CanAfford") ~= false
end

local PANEL_W = 625
local FULLSCREEN = { MouseButtonArea = true, fullscreendarkening = true }
local function centerMenu(menu)
    local holder = LUI.UIElement.new()
    local shift = 960 - PANEL_W / 2
    holder:SetAnchorsAndPosition(0, 1, 0, 1, shift, shift + 1920, 0, 1080)
    pcall(function() holder:setHandleMouse(false) end)
    local kids = {}
    local ok, c = pcall(function() return menu:getFirstChild() end)
    while ok and c ~= nil do
        local id = get(c, "id")
        local skip = false
        for name in pairs(FULLSCREEN) do if isName(id, name) then skip = true end end
        if not skip then kids[#kids + 1] = c end
        ok, c = pcall(function() return c:getNextSibling() end)
    end
    if #kids == 0 or type(get(kids[1], "RemoveFromParent")) ~= "function" then return menu end
    menu:addElement(holder)
    for _, kid in ipairs(kids) do
        if method(kid, "RemoveFromParent") then holder:addElement(kid) end
    end
    return holder
end
local function closeMenu(controller)
    local ds = get(get(get(rawget(_G, "_DataSources"), "in_game"), "purchase_menu"), "current_menu_close_notify")
    local ok, channel = pcall(function() return ds:GetValue(controller) end)
    if ok and channel ~= nil then notifyServer(channel, 1) end
end

local function machineState()
    local pages = get(rawget(_G, "BO7CustomPerks"), "hudPages")
    local v = tonumber(pages and pages[19]) or 0
    return math.max(1, math.min(4, math.floor(v / 2) + 1)), v % 2 == 1
end

local function pickTargets(all, tab, controller, n)
    local picks = {}
    for i, item in ipairs(all) do
        if canLandOn(item, tab, controller) then picks[#picks + 1] = i end
    end
    local canAfford = get(rawget(_G, "CurrencyUtils"), "CanAfford")
    local chosen, spent = {}, 0
    while #chosen < n and #picks > 0 do
        local k = math.random(#picks)
        local item = all[picks[k]]
        table.remove(picks, k)
        local cost = tonumber(get(item, "dynamiccost")) or 0
        local currency = get(get(item, "currencydata"), "currencyname")
        local ok = true
        if type(canAfford) == "function" and currency ~= nil and #chosen > 0 then
            local okC, r = pcall(canAfford, controller, currency, spent + cost)
            ok = not okC or r ~= false
        end
        if ok then
            chosen[#chosen + 1] = item
            spent = spent + cost
        end
    end
    return chosen
end

local MACHINE = "gcp_wunderfizz_machine"
local MACH_T, MACH_H = 190, 800
local MACH_W = math.floor(MACH_H * 1481 / 2000)
local MACH_L = 312 - math.floor(MACH_W / 2)
local GAP_L, GAP_R = MACH_L + MACH_W * 498 / 1481, MACH_L + MACH_W * 998 / 1481
local RX, RHALF = math.floor((GAP_L + GAP_R) / 2), math.floor((GAP_R - GAP_L) / 2) - 3


local function reelRow(k, n)
    if n <= 1 then return math.floor(MACH_T + MACH_H * 0.495), 90 end
    local top, bottom = MACH_T + MACH_H * 0.3, MACH_T + MACH_H * 0.67
    local h = (bottom - top) / n
    return math.floor(top + h * (k - 0.5)), math.min(90, math.floor(h - 20))
end

local LAYOUTS = {
    machine = {
        rx = RX, rhalf = RHALF, pad = { 4, 10, 6, 3 }, row = reelRow, nameSize = 22,
        nameY = function(k) return MACH_T + MACH_H + 4 + (k - 1) * 22 end,
        statusY = function(n, y, icon) return n > 1 and (MACH_T + MACH_H * 0.2) or (y - icon / 2 - 48) end,
    },

    panel = {
        rx = CX, rhalf = HALF, pad = { 6, 16, 10, 6 }, nameSize = 26,
        row = function(k, n) return 610 - (n - 1) * 85 + (k - 1) * 170, ICON end,
        nameY = function(k, y, icon) return y + icon / 2 + 18 end,
        statusY = function(n, y, icon) return y - icon / 2 - 70 end,
    },
}
do
    local y1 = LAYOUTS.panel.row(1, 1)
    local y4 = LAYOUTS.panel.row(4, 4)
    assert(y1 == 610 and LAYOUTS.panel.row(1, 4) == 355 and y4 == 865, "panel reel rows")
    assert(MACH_W == 592 and RX == 314 and RHALF == 96, "machine gap: " .. MACH_W .. " " .. RX .. " " .. RHALF)
    local y1, i1 = reelRow(1, 1)
    local y4, i4 = reelRow(4, 4)
    assert(y1 == 586 and i1 == 90 and i4 == 54 and y4 + i4 / 2 < MACH_T + MACH_H, "reel rows")
    assert(i4 / 2 + 6 < RHALF, "a reel's window fits the gap")
end

local function attach(menu)
    if not S.enabled or menu == nil or S.menus[menu] or not classicOn() then return end
    S.menus[menu] = true
    local controller = tonumber(get(menu, "_controllerIndex")) or 0
    local wanted = machineState()
    local isMachine = machineLook()
    local L = isMachine and LAYOUTS.machine or LAYOUTS.panel
    hideNative(menu, isMachine)
    local okC, holder = pcall(centerMenu, menu)
    if not okC or holder == nil then holder = menu end
    local group = LUI.UIElement.new()
    group:SetAnchorsAndPosition(0, 1, 0, 1, 0, 1920, 0, 1080)
    pcall(function() group:setHandleMouse(false) end)
    holder:addElement(group)

    local machine = isMachine and material(MACHINE)
    if machine then
        local m = box(group, WHITE, 1, MACH_L, MACH_T, MACH_L + MACH_W, MACH_T + MACH_H)
        pcall(function() m:setImage(machine, 0) end)
    end
    local status = label(group, MACH_T + MACH_H * 0.26, MACH_T + MACH_H * 0.26 + 32, 28, "", GOLD)
    local st = { waits = 0, reels = {} }

    local rx, rhalf, pad = L.rx, L.rhalf, L.pad
    local function buildReel(y, icon, k)

        local o, w = icon / 2 + pad[3], pad[3] - pad[4]
        box(group, GOLD, 1, rx - o, y - o, rx + o, y - o + w)
        box(group, GOLD, 1, rx - o, y + o - w, rx + o, y + o)
        box(group, GOLD, 1, rx - o, y - o, rx - o + w, y + o)
        box(group, GOLD, 1, rx + o - w, y - o, rx + o, y + o)
        local r = { y = y, icon = icon, step = math.floor(icon * 1.18), icons = {} }
        for i = 1, POOL do r.icons[i] = { e = box(group, WHITE, 0, 0, 0, 1, 1) } end
        local nt = L.nameY(k, y, icon)
        r.name = label(group, nt, nt + L.nameSize + 4, L.nameSize, "", WHITE)
        return r
    end
    local function place(r, p)
        local first = math.floor(p) - 2
        local icon = r.icon
        for j = first, first + POOL - 1 do
            local slot = r.icons[j % POOL + 1]
            if slot.j ~= j then
                slot.j = j
                local m = material(get(st.all[stripItem(j, #st.all)], "image"))
                if m then pcall(function() slot.e:setImage(m, 0) end) end
            end
            local x = rx + (p - j) * r.step
            local d = math.abs(x - rx)
            slot.e:SetAnchorsAndPosition(0, 1, 0, 1, x - icon / 2, x + icon / 2, r.y - icon / 2, r.y + icon / 2)

            slot.e:SetAlpha(math.max(0, math.min(1, (rhalf + pad[1] - icon / 2 - d) / (icon / 2))))
        end
        local passing = math.floor(p + 0.5)
        if passing ~= r.passing then
            r.passing = passing
            local t = now()
            if not st.lastTick or t - st.lastTick > 45 then st.lastTick = t; sound(TICK_SOUND) end
        end
    end

    local function tick()
        if not S.enabled then return end

        local okP, parent = pcall(function() return menu:getParent() end)
        if okP and parent ~= nil then st.shown = true elseif st.shown or st.waits > 150 then return end
        hideNative(menu, isMachine)
        local t = now()
        if not st.shown then
            st.waits = st.waits + 1
        elseif not st.all then
            st.waits = st.waits + 1
            local all, tab = perkItems(menu, controller)
            if all and #all > 0 then
                st.all = all
                local targets = pickTargets(all, tab, controller, wanted)
                if #targets == 0 then
                    local y, icon = L.row(1, 1)
                    local r = buildReel(y, icon, 1)
                    place(r, 0)
                    local sy = L.statusY(1, y, icon)
                    status:SetAnchorsAndPosition(0, 1, 0, 1, CX - HALF, CX + HALF, sy, sy + 32)
                    status:setText("NO PERK YOU CAN BUY")
                    status:SetRGB(RED)
                    st.doneAt = t + HOLD_MS
                else

                    for k, item in ipairs(targets) do
                        local y, icon = L.row(k, #targets)
                        local r = buildReel(y, icon, k)
                        for i, it in ipairs(all) do if it == item then r.J = landingIndex(i, #all) end end
                        r.item, r.stopMs = item, SPIN_MS + (k - 1) * 350
                        st.reels[k] = r
                    end

                    local topY, topIcon = L.row(1, #targets)
                    local sy = L.statusY(#targets, topY, topIcon)
                    status:SetAnchorsAndPosition(0, 1, 0, 1, CX - HALF, CX + HALF, sy, sy + 32)
                    status:setText(#targets > 1 and ("SPINNING x" .. #targets .. "...") or "SPINNING...")
                    st.t0 = t
                end
            elseif st.waits > 150 then

                group:SetAlpha(0)
                showNative(menu)
                return
            end
        elseif st.t0 and not st.landed then
            local done = true
            for _, r in ipairs(st.reels) do
                local x = math.min(1, (t - st.t0) / r.stopMs)
                place(r, r.J * ease(x))
                if x >= 1 and not r.landed then
                    r.landed = true
                    sound(LAND_SOUND)
                    r.name:setText(localize(get(r.item, "displayname")))
                    r.name:SetRGB(GOLD)
                end
                if not r.landed then done = false end
            end
            if done then
                st.landed = true
                status:setText("")
                st.buyNext, st.buyAt = 1, t
            end
        elseif st.buyNext then

            if t >= st.buyAt then
                local r = st.reels[st.buyNext]
                notifyServer(get(r.item, "purchasenotify") or "perk_choice_purchase", get(r.item, "menuitemindex"))
                st.buyNext, st.buyAt = st.buyNext + 1, t + 300
                if st.buyNext > #st.reels then st.buyNext = nil; st.doneAt = t + HOLD_MS end
            end
        elseif st.doneAt and t >= st.doneAt then
            closeMenu(controller)
            return
        end
        local ok, timer = pcall(function() return group:Wait(TICK_MS) end)
        if ok and timer then timer.onComplete = tick end
    end
    tick()
end
S.attach = attach

local function roots()
    local lui, list = rawget(_G, "LUI"), {}
    local f = get(get(lui, "UIRoot"), "GetRootForControllerIndex")
    if type(f) == "function" then local ok, r = pcall(f, 0); if ok and r then list[#list + 1] = r end end
    f = get(lui, "GetRoot")
    if type(f) == "function" then local ok, r = pcall(f); if ok and r then list[#list + 1] = r end end
    local primary = get(lui, "primaryRoot")
    if primary then list[#list + 1] = primary end
    return list
end
local function findMenu(el, depth, budget)
    if el == nil or depth > 8 or budget.n <= 0 then return nil end
    local okC, c = pcall(function() return el:getFirstChild() end)
    while okC and c ~= nil and budget.n > 0 do
        budget.n = budget.n - 1
        if isName(get(c, "id"), "zmperkchoicemenu") then return c end
        local hit = findMenu(c, depth + 1, budget)
        if hit then return hit end
        okC, c = pcall(function() return c:getNextSibling() end)
    end
end


local PROMPT_TEXT = "MELEE TO MULTIPLY THE AMOUNT OF PERKS PURCHASED AT ONCE"
local function promptBuild(root)
    local p = LUI.UIElement.new()
    p:SetAnchorsAndPosition(0.5, 0.5, 0.5, 0.5, 0, 0, 0, 0)
    pcall(function() p:setHandleMouse(false) end)
    p:SetAlpha(0)
    root:addElement(p)
    local function txt(l, t, r, b, size, align, rgb)
        local e = LUI.UIText.new()
        e:SetAnchorsAndPosition(0.5, 0.5, 0.5, 0.5, l, r, t, b)
        local font = get(rawget(_G, "FONT_HANDLE"), "PrimaryBold")
        if font then pcall(function() e:SetFont(font) end) end
        pcall(function() e:SetFontSize(size * (rawget(_G, "_PT") or 1)) end)
        pcall(function() e:SetAlignment(align) end)
        pcall(function() e:SetWordWrap(false) end)
        e:SetRGB(rgb)
        p:addElement(e)
        return e
    end
    txt(-225, 284, 500, 306, 20, LUI.Alignment.Left, WHITE):setText(PROMPT_TEXT)

    local mult = txt(235, 186, 340, 246, 56, LUI.Alignment.Left, GOLD)
    S.prompt = { panel = p, mult = mult, root = root, shown = false }
end
local function promptUpdate(show)
    local root = nil
    local getRoot = get(rawget(_G, "LUI"), "GetRoot")
    if type(getRoot) == "function" then local ok, r = pcall(getRoot); if ok then root = r end end
    if S.prompt and S.prompt.root ~= root then S.prompt = nil end
    if show and not S.prompt and root then pcall(promptBuild, root) end
    local P = S.prompt
    if not P then return end
    if show then
        local mult = machineState()
        if mult ~= P.multShown then P.multShown = mult; P.mult:setText(mult .. "x") end
    end
    if show ~= P.shown then P.shown = show; P.panel:SetAlpha(show and 1 or 0, 100) end
end

local function step()
    if not S.enabled then return false end
    S.frames = (S.frames or 0) + 1
    if S.frames % 3 ~= 0 and (S.search or 0) == 0 then return true end

    local frontend = get(rawget(_G, "Engine"), "InFrontend")
    local okF, isFront = false, nil
    if type(frontend) == "function" then okF, isFront = pcall(frontend) end
    if not okF or isFront ~= false then
        S.lastId = 0
        if S.prompt then pcall(promptUpdate, false) end
        return true
    end
    local omnvar = get(rawget(_G, "Game"), "getomnvar")
    local ok, id = false, nil
    if type(omnvar) == "function" then ok, id = pcall(omnvar, 0, "ui_purchasemenu_id") end
    id = ok and tonumber(id) or 0

    local _, near = machineState()
    pcall(promptUpdate, near and id == 0 and classicOn())
    if id ~= S.lastId then
        S.lastId = id
        S.search = (id ~= 0 and classicOn()) and 60 or 0
    end
    if (S.search or 0) > 0 then
        S.search = S.search - 1
        local seen = {}
        for _, root in ipairs(roots()) do
            local menu = not seen[root] and findMenu(root, 0, { n = 3000 })
            seen[root] = true
            if menu then
                S.search = 0
                attach(menu)
                break
            end
        end
    end
    return true
end
local dw = get(rawget(_G, "Frame"), "DoWork")
local queue = get(dw, "Queue")
if type(queue) == "function" then pcall(queue, dw, step) end
