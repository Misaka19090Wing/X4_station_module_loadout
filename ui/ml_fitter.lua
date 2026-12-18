-- Station Module Loadout: one panel inside the vanilla station build menu that
-- sets the turrets and the shields of every module of the station at once.
--
-- WHY THERE IS NO MISSION DIRECTOR HERE. A module's turrets and shields live in
-- the station's construction plan, and the build menu already owns that plan:
-- the pencil on a module edits exactly these values, and "confirm changes" makes
-- the game price and build them. So the panel writes the plan through the same
-- C calls vanilla's own loadout editor uses and stops there. The player keeps the
-- normal confirm step, with the normal price and the normal build time.
--   menu_station_configuration.lua:1010-1027 | buttonConfirmLoadout, the recipe
--     showConstructionMap -> callLoadoutFunction -> UpdateConstructionMapItemLoadout
--   menu_station_configuration.lua:762-793  | buttonSelectGroupUpgrade, how a
--     turret/shield group entry in upgradeplan is set
--
-- READ ONLY READS. The panel reads the plan from menu.constructionplan (vanilla
-- fills it from GetBuildMapConstructionPlan2) and live group data per module
-- MACRO, through GetUpgradeGroups/GetUpgradeGroupInfo. Per macro, not per module:
-- a macro's hardpoints are the same on every copy of it, so a station of twelve
-- identical defence modules costs one read, not twelve.
--
-- The panel takes the module browser's region, which is empty whenever the
-- browser is closed, and stands down entirely while the browser or the loadout
-- editor is open. Both are exclusive with it by construction.
--
-- ATTRIBUTION AND COEXISTENCE. The way a panel is added to the station
-- configuration screen (append a table in displayPlan, remove it again in
-- viewCreated) follows GHOSTau's Station Planner, Designer & Optimiser, with
-- his permission to rebuild the approach. He asked that every function and
-- variable be renamed and that both mods work together, so:
--   * nothing here publishes a global except `x4sml`; every helper is a chunk
--     local prefixed x4sml_ / X4SML_, every menu field is x4sml_*, the frame
--     border is "x4sml_panel", the log prefix is "X4SML|", and the text page is
--     20261212 (his is 20260803);
--   * our table is removed from viewCreated BY IDENTITY, not by a recorded
--     index, so the other mod removing its own table first cannot shift our
--     index onto one of vanilla's;
--   * every hook (displayPlan, viewCreated, displayLeftBar, cleanup) calls the
--     method it replaced, so the two wrap chains stack in either order.

local ffi = require("ffi")
local C = ffi.C

local x4sml_mod = { VERSION = 1 }

-- The text page claimed by this extension (t\0001*.xml).
local X4SML_PAGE = 20261212

local x4sml_t = {
    title = 1, turret = 2, shield = 3, apply = 4, apply_tip = 5,
    none = 6, module = 7, slots_t = 8, slots_s = 9,
    pick = 10, applied = 11, failed = 12, no_modules = 13, hint = 14,
    count = 15, tip_hide = 16, tip_show = 17,
    replace = 18, tip_replace = 19, clear = 20,
}

-- Last-resort English text, identical to t/0001.xml, used only when ReadText
-- cannot resolve the page (a missing or broken t/ file, or a language with
-- no file of its own and no working base fallback). Without it the panel
-- would show the engine's =ReadText<page>-<id>= placeholder instead of text.
local X4SML_EN = {
    [1] = "Station Module Loadout",
    [2] = "Turret",
    [3] = "Shield",
    [4] = "Apply",
    [5] = "Equip every module of the station that can take this equipment, then confirm the module changes",
    [6] = "Do not change",
    [7] = "Module",
    [8] = "Turrets",
    [9] = "Shields",
    [10] = "Choose a turret, a shield, or both.",
    [11] = "Modules changed: %s",
    [12] = "Modules not changed: %s",
    [13] = "No module of this station has turret or shield slots.",
    [14] = "The equipment is written into the construction plan. Confirm the module changes to build it.",
    [15] = "Amount",
    [16] = "Hide the module loadout panel",
    [17] = "Show the module loadout panel",
    [18] = "Replace all",
    [19] = "On: replace installed turrets and shields too, and offer Clear. Off: only fill empty slots.",
    [20] = "Clear (remove all)",
}

local function x4sml_resolve(id)
    if type(ReadText) == "function" then
        local ok, s = pcall(ReadText, X4SML_PAGE, id)
        if ok and type(s) == "string" and s ~= ""
           and not s:match("^=ReadText%d+%-%d+=?$")
           and s:sub(1, 1) ~= "{" and s:sub(1, 14) ~= "Page not found" then
            return s
        end
    end
    return X4SML_EN[id] or ("{" .. X4SML_PAGE .. "," .. id .. "}")
end

-- Every sentence with a number in it goes through this: a translated string whose
-- placeholders do not match its arguments raises, and a raise on a draw path is a
-- blank panel.
local function x4sml_fill(id, ...)
    local ok, s = pcall(string.format, x4sml_resolve(id), ...)
    return ok and s or nil
end

local function x4sml_log(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    if type(DebugError) == "function" then
        pcall(DebugError, "X4SML| " .. (ok and msg or tostring(fmt)))
    end
end

local function x4sml_macro_name(macro)
    if type(GetMacroData) == "function" then
        local ok, name = pcall(GetMacroData, macro, "name")
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return macro
end

local function x4sml_menu_num(name, fallback)
    local H = rawget(_G, "Helper")
    if type(H) ~= "table" then return fallback end
    local v = tonumber(H[name])
    if v and v == v then return v end
    return fallback
end

local x4sml_state = {
    menu = nil,
    our_index = nil,
    pending_strip = false,
    turret = nil,
    shield = nil,
    key = nil,
    model = nil,
    our_table = nil,
    status = nil,
    status_color = nil,
    -- Replace all: off only fills empty slots; on overwrites installed equipment
    -- too and adds the Clear entry to both dropdowns. Session memory like folded.
    replace = false,
    -- START FOLDED. The panel shares its region with other build-menu mods (see
    -- x4sml_region()), and one that opens itself over somebody else's controls is the
    -- ruder default. The square toggle at the bottom of the left bar opens it, and
    -- that choice then lasts the session: session memory, deliberately not saved,
    -- so the next game start goes back to folded.
    folded = true,
}

-- ===========================================================================
-- 1. READING THE PLAN
-- ===========================================================================

-- The groups of one module macro, read once. `component` is a live module when the
-- player has one built (so counts are the real ones) and 0 for a plan-only module,
-- which is the case vanilla's own getUpgradeData handles by passing the macro.
local function x4sml_read_groups(component, macro)
    local turret, shield = {}, {}
    local function read(grouptype, out)
        local n = 0
        local ok = pcall(function()
            n = tonumber(C.GetNumUpgradeGroups(component, macro)) or 0
            if n <= 0 then return end
            local buf = ffi.new("UpgradeGroup[?]", n)
            n = tonumber(C.GetUpgradeGroups(buf, n, component, macro)) or 0
            for i = 0, n - 1 do
                local path, group = ffi.string(buf[i].path), ffi.string(buf[i].group)
                local info = C.GetUpgradeGroupInfo(component, macro, path, group, grouptype)
                local total = info and tonumber(info.total) or 0
                if total and total > 0 then
                    out[#out + 1] = {
                        path = path, group = group,
                        macro = ffi.string(info.currentmacro),
                        count = tonumber(info.count) or 0,
                        total = total,
                    }
                end
            end
        end)
        if not ok then x4sml_log("groups (%s) for %s unreadable", grouptype, tostring(macro)) end
    end
    read("turret", turret)
    read("shield", shield)
    return turret, shield
end

-- Vanilla's own compatibility test for a group, which is the one the loadout
-- editor uses to build its picker: menu_station_configuration.lua:2404-2408.
local function x4sml_fits(component, macro, group, grouptype, candidate)
    local ok, res = pcall(C.IsUpgradeGroupMacroCompatible, component, macro,
                          group.path, group.group, grouptype, candidate)
    return ok and (res == true or res == 1)
end

local function x4sml_slot_sum(groups)
    local total = 0
    for i = 1, #groups do total = total + (groups[i].total or 0) end
    return total
end

-- The plan entries, authoritative, for the apply pass. The panel's own display
-- reads menu.constructionplan instead, which vanilla keeps from this same call.
local function x4sml_read_plan(menu)
    local out = {}
    if not menu.holomap or menu.holomap == 0 then return out end
    local ok = pcall(function()
        local n = tonumber(C.GetNumBuildMapConstructionPlan(menu.holomap, false)) or 0
        if n <= 0 then return end
        local buf = ffi.new("UIConstructionPlanEntry2[?]", n)
        n = tonumber(C.GetBuildMapConstructionPlan2(menu.holomap, menu.container, false, buf, n)) or 0
        for i = 0, n - 1 do
            out[#out + 1] = {
                idx = tonumber(buf[i].idx),
                macro = ffi.string(buf[i].macroid),
                component = buf[i].componentid,
            }
        end
    end)
    if not ok then x4sml_log("construction plan unreadable") end
    return out
end

-- One model per plan shape: the module macros, their group counts, and the
-- turret/shield macros that fit at least one of them. Rebuilt when the station or
-- the number of plan entries changes, which is every add, copy and removal.
local function x4sml_build_model(menu)
    local entries = (type(menu.constructionplan) == "table") and menu.constructionplan or {}
    local bymacro, order = {}, {}
    for i = 1, #entries do
        local e = entries[i]
        if type(e) == "table" and type(e.macro) == "string" and e.macro ~= "" then
            local t = bymacro[e.macro]
            if not t then
                t = { macro = e.macro, count = 0, sample = 0, turret = {}, shield = {} }
                bymacro[e.macro] = t
                order[#order + 1] = t
            end
            t.count = t.count + 1
            -- A built copy answers live counts, a planned one only the macro.
            if (t.sample == 0) and e.component and e.component ~= 0 then t.sample = e.component end
        end
    end

    local list = {}
    for i = 1, #order do
        local t = order[i]
        t.turret, t.shield = x4sml_read_groups(t.sample, t.macro)
        t.slots_t, t.slots_s = x4sml_slot_sum(t.turret), x4sml_slot_sum(t.shield)
        if t.slots_t + t.slots_s > 0 then
            t.name = x4sml_macro_name(t.macro)
            list[#list + 1] = t
        end
    end

    local function pickers(blueprints, grouptype)
        local out = {}
        for i = 1, #(blueprints or {}) do
            local w = blueprints[i]
            if type(w) == "table" and type(w.macro) == "string" and w.macro ~= "" then
                local hit = false
                for j = 1, #list do
                    local t = list[j]
                    local groups = (grouptype == "turret") and t.turret or t.shield
                    for k = 1, #groups do
                        if x4sml_fits(t.sample, t.macro, groups[k], grouptype, w.macro) then hit = true break end
                    end
                    if hit then break end
                end
                if hit then out[#out + 1] = { macro = w.macro, name = x4sml_macro_name(w.macro) } end
            end
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out
    end

    local wares = (type(menu.upgradewares) == "table") and menu.upgradewares or {}
    return {
        list = list,
        turrets = pickers(wares.turret, "turret"),
        shields = pickers(wares.shield, "shield"),
    }
end

local function x4sml_model(menu)
    local count = 0
    if type(menu.constructionplan) == "table" then count = #menu.constructionplan end
    local key = tostring(menu.container) .. "|" .. tostring(count) .. "|" .. tostring(menu.holomap)
    if x4sml_state.model and x4sml_state.key == key then return x4sml_state.model end
    local ok, built = pcall(x4sml_build_model, menu)
    if not ok then
        x4sml_log("x4sml_model build failed: %s", tostring(built))
        x4sml_state.model = { list = {}, turrets = {}, shields = {} }
    else
        x4sml_state.model = built
    end
    x4sml_state.key = key
    return x4sml_state.model
end

-- ===========================================================================
-- 2. WRITING THE PLAN
-- ===========================================================================

-- The count to fit when a group currently holds nothing: every slot of the group.
-- Vanilla's picker leaves the count alone and sets it to 1; a batch fit that put
-- one turret in a four-slot group would be a worse answer than doing nothing.
-- The module's CURRENT plan loadout, keyed by path and group. This is what the
-- build menu will build, which is what "already installed" means for a planned
-- module just as much as for a built one.
local function x4sml_plan_group_map(list)
    local map = {}
    if type(list) == "table" then
        for i = 1, #list do
            local g = list[i]
            if type(g) == "table" and type(g.path) == "string" and type(g.group) == "string" then
                map[g.path .. "|" .. g.group] = g
            end
        end
    end
    return map
end

local function x4sml_apply_one(menu, entry)
    local turret, shield = x4sml_read_groups(entry.component or 0, entry.macro)
    if #turret == 0 and #shield == 0 then return false end

    -- GetConstructionMapItemLoadout2 writes into buffers sized by the Counts
    -- call, so the struct must be allocated by Helper.getLoadoutHelper exactly
    -- as vanilla's refreshConstructionPlan does (:3469). A zeroed UILoadout has
    -- a NULL group buffer, the engine writes nothing into it, convertLoadout
    -- then reports every group as empty, and Replace all off still overwrote
    -- installed equipment.
    local load = Helper.getLoadoutHelper(C.GetConstructionMapItemLoadout2,
        C.GetConstructionMapItemLoadoutCounts2, menu.holomap, entry.idx,
        menu.container, entry.component or 0)
    -- Everything the module already carries, so the types this panel does not
    -- touch (ammo, drones) survive the write untouched.
    local plan = Helper.convertLoadout(entry.component or 0, entry.macro, load, nil, "UILoadout")
    if type(plan) ~= "table" then return false end

    local current = {
        turret = x4sml_plan_group_map(plan.turretgroup),
        shield = x4sml_plan_group_map(plan.shieldgroup),
    }
    local replace = x4sml_state.replace
    local changed = false

    local function rebuild(groups, grouptype, want)
        local out = {}
        local nowmap = current[grouptype]
        for i = 1, #groups do
            local g = groups[i]
            local now = nowmap[g.path .. "|" .. g.group]
            local macro = (now and now.macro) or ""
            local count = tonumber(now and now.count) or 0
            if type(macro) ~= "string" then macro = "" end
            if want == "clear" then
                -- Clear ignores compatibility: it just empties every group.
                if macro ~= "" or count > 0 then
                    macro, count = "", 0
                    changed = true
                end
            elseif want and x4sml_fits(entry.component or 0, entry.macro, g, grouptype, want) then
                -- Without Replace, a group that already holds equipment keeps it:
                -- the plan says so, or the built module itself still carries
                -- equipment in the group.
                local live = ((entry.component or 0) ~= 0)
                    and type(g.macro) == "string" and g.macro ~= ""
                if replace or (macro == "" and not live) then
                    if macro ~= want or count ~= g.total then changed = true end
                    macro, count = want, g.total
                end
            end
            out[i] = { macro = macro, count = count, path = g.path, group = g.group }
        end
        return out
    end
    plan.turretgroup = rebuild(turret, "turret", x4sml_state.turret)
    plan.shieldgroup = rebuild(shield, "shield", x4sml_state.shield)
    if not changed then return false end

    Helper.callLoadoutFunction(plan, nil, function(loadout)
        return C.UpdateConstructionMapItemLoadout(menu.holomap, entry.idx, menu.container, loadout)
    end)
    return true
end

local function x4sml_redraw(menu)
    if type(menu) ~= "table" then return end
    if menu.refreshPlan then pcall(menu.refreshPlan) end
    if menu.displayMenu then pcall(menu.displayMenu) end
end

local function x4sml_do_apply(menu)
    if not x4sml_state.turret and not x4sml_state.shield then
        x4sml_state.status, x4sml_state.status_color = x4sml_resolve(x4sml_t.pick), "text_warning"
        return
    end
    -- Vanilla's own order before touching plan items, so the item indices this
    -- pass writes to are the ones the menu is showing.
    if menu.showConstructionMap then
        pcall(function() menu.showConstructionMap() end)
    end

    local entries = x4sml_read_plan(menu)
    local done, failed = 0, 0
    for i = 1, #entries do
        local ok, changed = pcall(x4sml_apply_one, menu, entries[i])
        if not ok then
            failed = failed + 1
            x4sml_log("module %s (%s): %s", tostring(entries[i].macro),
                tostring(entries[i].idx), tostring(changed))
        elseif changed then
            done = done + 1
        end
    end

    x4sml_state.key = nil
    x4sml_state.status_color = (done > 0) and "text_positive" or "text_warning"
    x4sml_state.status = x4sml_fill(x4sml_t.applied, tostring(done))
    if failed > 0 then x4sml_state.status = (x4sml_state.status or "") .. " " .. (x4sml_fill(x4sml_t.failed, tostring(failed)) or "") end
    x4sml_redraw(menu)
end

-- ===========================================================================
-- 3. THE PANEL
-- ===========================================================================

local X4SML_COLS = 4

local function x4sml_header_props()
    return {
        font = Helper.headerRow1Font or Helper.standardFontBold,
        fontsize = Helper.headerRow1FontSize or Helper.standardFontSize,
        x = Helper.headerRow1Offsetx,
        minRowHeight = Helper.headerRow1Height,
        cellBGColor = Color["row_background"],
        titleColor = Color["row_title"],
    }
end

-- The module browser's own geometry: when it is closed that region is empty, and
-- the panel stands where the browser would have.
--
-- SHIFTED DOWN ONE TITLE BAR. x4ep_planner draws its own panel in exactly this
-- region, starting at modulesData.offsetY, and its fold control sits in that
-- panel's title row at the top. Drawn at the same y this panel covered it and the
-- planner could no longer be folded away. One title bar lower, the two title rows
-- and their fold controls are staggered and both reachable; whichever is in the
-- way is folded with its own control.
local function x4sml_region(menu)
    local md = (type(menu) == "table" and type(menu.modulesData) == "table") and menu.modulesData or nil
    local width = md and tonumber(md.width)
    local vh = x4sml_menu_num("viewHeight", 1080)
    local border = x4sml_menu_num("borderSize", 4)
    local title = tonumber(menu and menu.titleData and menu.titleData.height)
    if not title or title <= 0 then title = 40 end
    local y = ((md and tonumber(md.offsetY)) or 0) + title + 2 * border
    return {
        width = (width and width > 0) and width or math.floor(0.25 * x4sml_menu_num("viewWidth", 1920)),
        x = (md and tonumber(md.offsetX)) or x4sml_menu_num("standardTextOffsetx", 5),
        y = y,
        cap = math.max(160, vh - y - 4 * border),
    }
end

local function x4sml_claim(frame, tableobj)
    if type(frame.content) ~= "table" then return end
    x4sml_state.our_index = #frame.content
    x4sml_state.our_table = tableobj
    x4sml_state.pending_strip = x4sml_state.our_index > 0
end

local function x4sml_opt(id, label)
    return { id = id, text = label, icon = "", displayremoveoption = false, mouseovertext = "" }
end

local function x4sml_text_row(ftable, label, colorid, wrap)
    local row = ftable:addRow(false, {})
    row[1]:setColSpan(X4SML_COLS):createText(label, {
        color = Color[colorid or "text_normal"],
        fontsize = Helper.standardFontSize,
        wordwrap = wrap or nil,
    })
    return row
end

local function x4sml_dropdown_row(ftable, label, options, current, on_pick)
    local row = ftable:addRow(true, {})
    row[1]:createText(label, { color = Color["text_lowlight"], fontsize = Helper.standardFontSize })
    row[2]:setColSpan(X4SML_COLS - 1):createDropDown(options, {
        startOption = function() return tostring(current or "none") end,
    }):setTextProperties({ halign = "center" })
    row[2].handlers.onDropDownConfirmed = function(_, id)
        on_pick(id)
    end
    return row
end

-- A checkbox in vanilla's shape: label across every column but the last, box
-- in the last one, and the engine hands the handler the state AFTER the click.
local function x4sml_checkbox_row(ftable, label, checked, on_toggle, mouseover)
    local row = ftable:addRow(true, {})
    row[1]:setColSpan(X4SML_COLS - 1):createText(label, {
        color = Color["text_normal"],
        fontsize = Helper.standardFontSize,
        mouseOverText = mouseover or "",
    })
    local box = row[math.max(2, X4SML_COLS)]
    box:createCheckBox(checked and true or false, {
        width = Helper.standardTextHeight,
        height = Helper.standardTextHeight,
        mouseOverText = mouseover or "",
        active = true,
    })
    box.handlers.onClick = function(_, now)
        on_toggle(now and true or false)
    end
    return row
end

local function x4sml_draw(frame, menu)
    -- Folded, the panel is not there at all: the left bar's square toggle is the
    -- only thing left on screen, and the whole region goes back to whatever else
    -- draws in it.
    if x4sml_state.folded then return end
    local r = x4sml_region(menu)

    -- Frameborders do not become frame children, so this does not disturb the
    -- viewCreated index the strip below depends on.
    local panel
    if frame.addFrameBorder then
        local props = { offset = Helper.standardContainerOffset, active = true }
        if Helper.getFrameBorderColor and menu.panelState then
            local okc, c = pcall(Helper.getFrameBorderColor, menu, true, menu.panelPins and menu.panelPins.leftmenu)
            if okc then props.color = c end
        end
        if Helper.getFrameBorderLineWidth and menu.panelState then
            local okw, w = pcall(Helper.getFrameBorderLineWidth, menu, true)
            if okw then props.linewidth = w end
        end
        local okf, p = pcall(frame.addFrameBorder, frame, "x4sml_panel", props)
        if okf then panel = p else x4sml_log("frameborder: %s", tostring(p)) end
    end

    local ftable = frame:addTable(X4SML_COLS, {
        tabOrder = 2,                        -- interactive cells live here; never 0
        width = r.width,
        x = r.x,
        y = r.y,
        reserveScrollBar = true,
        -- The panel starts one title bar lower than the region it borrows, so it
        -- is capped to the room left below that instead of running off-screen.
        maxVisibleHeight = r.cap,
        highlightMode = "on",
        backgroundID = "solid",
        backgroundColor = Color["table_background_3d_editor"],
        backgroundPadding = Helper.standardContainerOffset,
        frameborder = panel and panel.id or nil,
    })

    local row = ftable:addRow(false, {})
    row[1]:setColSpan(X4SML_COLS):createText(x4sml_resolve(x4sml_t.title), x4sml_header_props())

    x4sml_text_row(ftable, x4sml_resolve(x4sml_t.hint), "text_lowlight", true)

    x4sml_checkbox_row(ftable, x4sml_resolve(x4sml_t.replace), x4sml_state.replace, function(now)
        x4sml_state.replace = now
        -- Clear only exists while replacing, and a selection that no longer has
        -- an option must not survive the tick that removed the option.
        if not now then
            if x4sml_state.turret == "clear" then x4sml_state.turret = nil end
            if x4sml_state.shield == "clear" then x4sml_state.shield = nil end
        end
        x4sml_state.status = nil
        x4sml_redraw(menu)
    end, x4sml_resolve(x4sml_t.tip_replace))

    local m = x4sml_model(menu)
    local none = x4sml_opt("none", x4sml_resolve(x4sml_t.none))
    local clear = x4sml_opt("clear", x4sml_resolve(x4sml_t.clear))

    local turret_options = { none }
    if x4sml_state.replace then turret_options[#turret_options + 1] = clear end
    for i = 1, #m.turrets do turret_options[#turret_options + 1] = x4sml_opt(m.turrets[i].macro, m.turrets[i].name) end
    x4sml_dropdown_row(ftable, x4sml_resolve(x4sml_t.turret), turret_options, x4sml_state.turret, function(id)
        x4sml_state.turret = (id ~= "none") and id or nil
        x4sml_state.status = nil
        x4sml_redraw(menu)
    end)

    local shield_options = { none }
    if x4sml_state.replace then shield_options[#shield_options + 1] = clear end
    for i = 1, #m.shields do shield_options[#shield_options + 1] = x4sml_opt(m.shields[i].macro, m.shields[i].name) end
    x4sml_dropdown_row(ftable, x4sml_resolve(x4sml_t.shield), shield_options, x4sml_state.shield, function(id)
        x4sml_state.shield = (id ~= "none") and id or nil
        x4sml_state.status = nil
        x4sml_redraw(menu)
    end)

    row = ftable:addRow(true, {})
    row[1]:setColSpan(X4SML_COLS):createButton({
        active = (x4sml_state.turret ~= nil) or (x4sml_state.shield ~= nil),
        bgColor = Color["button_background_default"],
        mouseOverText = x4sml_resolve(x4sml_t.apply_tip),
    }):setText(x4sml_resolve(x4sml_t.apply), { halign = "center", fontsize = Helper.standardFontSize })
    row[1].handlers.onClick = function() x4sml_do_apply(menu) end

    if x4sml_state.status then x4sml_text_row(ftable, x4sml_state.status, x4sml_state.status_color, true) end

    if #m.list == 0 then
        x4sml_text_row(ftable, x4sml_resolve(x4sml_t.no_modules), "text_lowlight", true)
    else
        row = ftable:addRow(false, {})
        row[1]:createText(x4sml_resolve(x4sml_t.module), x4sml_header_props())
        row[2]:createText(x4sml_resolve(x4sml_t.slots_t), x4sml_header_props())
        row[3]:createText(x4sml_resolve(x4sml_t.slots_s), x4sml_header_props())
        row[4]:createText(x4sml_resolve(x4sml_t.count), x4sml_header_props())
        for i = 1, #m.list do
            local t = m.list[i]
            row = ftable:addRow(false, {})
            row[1]:createText(t.name, { color = Color["text_normal"], fontsize = Helper.standardFontSize })
            row[2]:createText(tostring(t.slots_t), {
                color = Color["text_normal"], fontsize = Helper.standardFontSize,
                font = Helper.standardFontMono, halign = "right",
            })
            row[3]:createText(tostring(t.slots_s), {
                color = Color["text_normal"], fontsize = Helper.standardFontSize,
                font = Helper.standardFontMono, halign = "right",
            })
            row[4]:createText("\195\151" .. tostring(t.count), {
                color = Color["text_lowlight"], fontsize = Helper.standardFontSize,
                font = Helper.standardFontMono, halign = "right",
            })
        end
    end

    x4sml_claim(frame, ftable)
end

-- ===========================================================================
-- 4. HOOKING THE MENU
-- ===========================================================================

local function x4sml_find_menu(name)
    local list = rawget(_G, "Menus")
    if type(list) ~= "table" then return nil end
    for _, m in ipairs(list) do
        if type(m) == "table" and m.name == name then return m end
    end
    return nil
end

-- THE FOLD TOGGLE lives in the vanilla left bar, as one more square category
-- button below the last one, in the same shape vanilla builds them:
--   menu_station_configuration.lua:1920-1930 | a 1-column table, width
--     frameworkData.sidebarWidth, tabOrder 2
--   :1956-1977 | a fixed row per entry, a button as high as the bar is wide, with
--     setIcon(icon, { color = function() ... end })
-- Appended to the table vanilla just built rather than to a table of our own, so
-- it scrolls with the bar and cannot overlap anything the bar already owns.
local function x4sml_sidebar_toggle(frame, menu, index)
    if menu.loadoutMode then return end
    local lbar = (type(frame.content) == "table") and index and frame.content[index] or nil
    if type(lbar) ~= "table" or type(lbar.addRow) ~= "function" then return end
    local side = (type(menu.frameworkData) == "table" and tonumber(menu.frameworkData.sidebarWidth)) or 32
    local row = lbar:addRow("x4sml_panel", { fixed = true, bgColor = Color["row_background_blue"] })
    row[1]:createButton({
        active = true,
        height = side,
        mouseOverText = x4sml_resolve(x4sml_state.folded and x4sml_t.tip_show or x4sml_t.tip_hide),
        bgColor = Color["button_background_default"],
    }):setIcon("shipbuildst_turretgroups", {
        -- Dimmed while the panel is folded, the same way vanilla dims a category
        -- with nothing in it.
        color = function() return x4sml_state.folded and Color["icon_inactive"] or Color["icon_normal"] end,
    })
    row[1].handlers.onClick = function()
        x4sml_state.folded = not x4sml_state.folded
        x4sml_redraw(menu)
    end
end

function x4sml_mod.cleanup()
    x4sml_state.model, x4sml_state.key, x4sml_state.status = nil, nil, nil
    x4sml_state.pending_strip, x4sml_state.our_index, x4sml_state.our_table = false, nil, nil
end

function x4sml_mod.arm()
    local m = x4sml_find_menu("StationConfigurationMenu")
    if not m then
        x4sml_log("StationConfigurationMenu not present, not armed")
        return
    end
    if m.x4sml_armed then return end
    m.x4sml_armed = true
    x4sml_state.menu = m

    if type(m.cleanup) == "function" then
        local orig = m.cleanup
        m.cleanup = function(...)
            pcall(x4sml_mod.cleanup)
            return orig(...)
        end
    end

    -- The left bar is rebuilt from config.leftBar on every displayMenu (:1920), so
    -- the toggle is appended to the fresh table each time rather than once.
    if type(m.displayLeftBar) == "function" then
        local orig = m.displayLeftBar
        m.displayLeftBar = function(frame, ...)
            -- The bar is whatever table this call added, not content[1]: another
            -- mod drawing into the info layer first must not receive our row.
            local index = nil
            if frame and type(frame.content) == "table" then index = #frame.content + 1 end
            orig(frame, ...)
            local ok, err = pcall(x4sml_sidebar_toggle, frame, m, index)
            if not ok then x4sml_log("left bar toggle: %s", tostring(err)) end
        end
    else
        x4sml_log("displayLeftBar is %s, no fold toggle in the left bar", type(m.displayLeftBar))
    end

    -- displayPlan is the last call before the frame is committed (:5949), which is
    -- where a table can still be appended and positioned.
    if type(m.displayPlan) == "function" then
        local orig = m.displayPlan
        m.displayPlan = function(frame, ...)
            local before = (frame and type(frame.content) == "table") and #frame.content or nil
            local ok = pcall(function()
                if not frame then return end
                -- The module browser and the loadout editor own this region.
                if m.container == nil or m.loadoutMode or m.modulesMode then return end
                x4sml_draw(frame, m)
            end)
            if not ok then
                -- A table we appended but did not claim would shift vanilla's
                -- positional unpack by one, so put the list back as we found it.
                if before and type(frame.content) == "table" then
                    for i = #frame.content, before + 1, -1 do frame.content[i] = nil end
                end
                x4sml_state.pending_strip = false
            end
            return orig(frame, ...)
        end
    end

    -- viewCreated unpacks the info layer's children POSITIONALLY
    -- (:5959-5977 | leftbartable, plantable, ...), so our table has to come back
    -- out of the list before vanilla binds them or the whole screen loses its map.
    if type(m.viewCreated) == "function" then
        local orig = m.viewCreated
        m.viewCreated = function(layer, ...)
            if x4sml_state.pending_strip then
                x4sml_state.pending_strip = false
                local n = select("#", ...)
                -- BY IDENTITY, not by the position recorded when we drew it. Other
                -- build-menu mods wrap this same viewCreated and remove their own
                -- tables first; an index recorded at draw time can then point at a
                -- vanilla table, and stripping that breaks the whole screen. The
                -- recorded index stays only as a fallback for the case that the
                -- engine ever stops handing us the same table object.
                local idx = nil
                local ours = x4sml_state.our_table
                if ours ~= nil then
                    for i = 1, n do
                        if (select(i, ...)) == ours then idx = i break end
                    end
                end
                if not idx and x4sml_state.our_index
                   and x4sml_state.our_index >= 1 and x4sml_state.our_index <= n then
                    idx = x4sml_state.our_index
                end
                if idx then
                    local out, k = {}, 0
                    for i = 1, n do
                        if i ~= idx then
                            k = k + 1
                            out[k] = (select(i, ...))
                        end
                    end
                    return orig(layer, unpack(out, 1, k))
                end
            end
            return orig(layer, ...)
        end
    end
end

x4sml_mod.arm()

x4sml = x4sml_mod
return x4sml_mod
