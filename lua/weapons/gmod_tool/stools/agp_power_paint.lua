-- PowerGrid: the paint tool (powergrid/sh_paint.lua holds the paint itself). Pick a look for a part's body, metal and trim in
-- the menu - a colour, a texture of the game or both; for each: keep what the part has, paint it, or back to its
-- original look. "Same look for body and metal" is on at first; the gold trim stays until a look is picked for it. Aim
-- at a part: it shows the new paint before the click. Left = paint the part, Sprint + left = its whole network,
-- right = take the aimed part's paint into the menu, reload = the original look (Sprint: the whole network).
-- The same settings are in the context menu: hold C, right click a part, "Paint ...".
TOOL.Tab = "SpaceGrid"
TOOL.Category = "Grid Power"
TOOL.Name = "#tool.agp_power_paint.name"
TOOL.Command = nil
TOOL.ConfigName = ""
local FIRST = { b = { "1", 70, 92, 128 }, m = { "0", 150, 156, 164 }, t = { "0", 214, 214, 208 } }   -- (mode, red, green, blue)
for s, d in pairs(FIRST) do
    TOOL.ClientConVar[s .. "_mode"] = d[1]
    TOOL.ClientConVar[s .. "_r"], TOOL.ClientConVar[s .. "_g"], TOOL.ClientConVar[s .. "_b"] = tostring(d[2]), tostring(d[3]), tostring(d[4])
    TOOL.ClientConVar[s .. "_tint"], TOOL.ClientConVar[s .. "_tex"], TOOL.ClientConVar[s .. "_size"] = "1", "", "3"
end
TOOL.ClientConVar["same"] = "1"
TOOL.Information = { { name = "left" }, { name = "left_net" }, { name = "right" }, { name = "reload" } }

local L = PowerGrid.L
if CLIENT then
    local function addNames()
        language.Add("tool.agp_power_paint.name", L("agp_tool_paint_name", "PowerGrid Paint"))
        language.Add("tool.agp_power_paint.desc", L("agp_tool_paint_desc", "Paint the parts of a network"))
        language.Add("tool.agp_power_paint.left", L("agp_tool_paint_left", "Paint the part you aim at"))
        language.Add("tool.agp_power_paint.left_net", L("agp_tool_paint_left_net", "Sprint + click: paint the whole network"))
        language.Add("tool.agp_power_paint.right", L("agp_tool_paint_right", "Take the paint of the part you aim at"))
        language.Add("tool.agp_power_paint.reload", L("agp_tool_paint_reload", "Back to the original look (Sprint: whole network)"))
        language.Add("agp_power_paint.prop", L("agp_pt_window", "Paint") .. " ...")
        language.Add("agp_power_paint.undo", L("agp_pt_window", "Paint"))
    end
    addNames()
    hook.Add("PowerGrid.LanguageChanged", "agp_power_paint.names", addNames)
end

local function settings(tool)
    local set = {}
    for _, s in ipairs(PowerGrid.PaintSurfaces) do
        set[s .. "m"] = math.Clamp(math.floor(tool:GetClientNumber(s .. "_mode")), 0, 2)
        set[s .. "c"] = tool:GetClientNumber(s .. "_tint") ~= 0
            and PowerGrid.PaintColorInt(tool:GetClientNumber(s .. "_r"), tool:GetClientNumber(s .. "_g"), tool:GetClientNumber(s .. "_b")) or nil
        set[s .. "t"] = PowerGrid.PaintTexNorm(tool:GetClientInfo(s .. "_tex"))
        set[s .. "s"] = math.Clamp(math.floor(tool:GetClientNumber(s .. "_size")), 1, #PowerGrid.PaintSizes)
    end
    if tool:GetClientNumber("same") ~= 0 then PowerGrid.PaintLink(set) end
    return set
end

local function act(tool, tr, set)
    local e = tr.Entity
    if not IsValid(e) or e:IsPlayer() then return false end
    if CLIENT then return PowerGrid.PaintSlots(e) ~= nil or e.IsAGPPower == true end
    if not PowerGrid.PaintSlots(e) and not e.IsAGPPower then return false end   -- (a ship's hull holds energy too, but is no part to paint here)
    local ply = tool:GetOwner()
    return PowerGrid.PaintDo(ply, e, ply:KeyDown(IN_SPEED), set, tr.HitPos)
end

function TOOL:LeftClick(tr) return act(self, tr, settings(self)) end
function TOOL:Reload(tr) return act(self, tr, PowerGrid.PaintDefaultSet) end

function TOOL:RightClick(tr)
    local e = tr.Entity
    if CLIENT or not PowerGrid.PaintSlots(e) then return false end
    local ply = self:GetOwner()
    for _, c in ipairs(PowerGrid.PaintAsSettings(PowerGrid.PaintOf(e))) do ply:ConCommand(c[1] .. " \"" .. c[2] .. "\"") end
    PowerGrid.PaintPlay(tr.HitPos, "take")
    PowerGrid.Say(ply, "agp_pt_taken", "Paint taken from this part.")
    return false
end

if CLIENT then
    -- the preview: the aimed part in the paint a click would give it (not in a seat, not with another tool). It follows the
    -- aim at once, and stays only while the aim is within NEAR pixels of the part, so a hand resting on an edge does not
    -- flip it on and off (as in SpaceGrid's paint tool)
    local NEAR = 3
    local shown
    local function near(ply, tr)
        local ang = tr.Normal:Angle()
        local px = math.tan(math.rad(ply:GetFOV() / 2)) * 1.5 / ScrH() * NEAR   -- (as a slope: GMod's fov is a 4:3 width)
        local r, u = ang:Right() * px, ang:Up() * px
        for _, off in ipairs({ r, -r, u, -u }) do
            if util.TraceLine({ start = tr.StartPos, endpos = tr.StartPos + (tr.Normal + off):GetNormalized() * 32768, filter = ply }).Entity == shown then return true end
        end
        return false
    end
    hook.Add("Think", "PowerGrid.PaintPreview", function()
        if IsValid(PowerGrid.PaintFrame) then shown = nil return end   -- (the context menu's window shows its own part)
        local ply = LocalPlayer()
        local wep = IsValid(ply) and ply:GetActiveWeapon()
        local e
        if IsValid(wep) and wep:GetClass() == "gmod_tool" and not ply:InVehicle() and GetConVar("gmod_toolmode"):GetString() == "agp_power_paint" then
            local tr = ply:GetEyeTrace()
            e = tr.Entity
            if e ~= shown and IsValid(shown) and near(ply, tr) then e = shown end
            if not PowerGrid.PaintSlots(e) then e = nil end
        end
        if e then
            PowerGrid.SetPaintPreview(e, PowerGrid.PaintMix(PowerGrid.PaintOf(e), PowerGrid.PaintSettings()))
        elseif shown then
            PowerGrid.SetPaintPreview(nil)
        end
        shown = e
    end)
end

function TOOL.BuildCPanel(panel)
    panel:Help(L("agp_tool_paint_help", "For each surface: a colour, a texture of the game, or both. Glass, screens, lights and liquids keep their look. The part you aim at shows the new paint before you click."))
    panel:Help(L("agp_pt_cmenu", "Also in the context menu: hold C, right click a part, Paint."))
    PowerGrid.PaintControls(panel)
end
