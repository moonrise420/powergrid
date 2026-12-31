-- PowerGrid: paint for the parts (the painting and texture function SpaceGrid has, for PowerGrid too). A part has up to
-- three surfaces that take paint, by the materials of its model: b = its stone body, m = its metal (bronze,
-- plates), t = its gold trim. Each: a colour, a texture of the game, or both. Glass, screens, lights, liquids, plants
-- and solar cells keep their look. Works on every part whose model uses these materials, also other addons'.
--   paint = { b = 0xRRGGBB, bt = "material/path", bs = size, m = ..., mt, ms, t = ..., tt, ts } or nil (unpainted);
--   a size is an index into PowerGrid.PaintSizes (nil = 48 units, the models' own).
-- It is kept on the part as three networked strings (so a player who joins later has it too), and copied and saved with
-- the part (duplicator modifier "agp_paint"). Drawing, menus: cl_paint.lua. The tool: agp_power_paint.lua.
local P = PowerGrid
P.PaintSurfaces = { "b", "m", "t" }
P.PaintSizes = { 12, 24, 48, 96, 192 }   -- (one picture of the texture covers about this many units)
P.PaintSizeDefault = 3
local SIZE_DEFAULT = P.PaintSizeDefault
local NW = { b = "agp_paint_b", m = "agp_paint_m", t = "agp_paint_t" }
P.PaintNW = NW

-- the materials that take paint: the surface each belongs to
local MATS = {
	["models/agp_power/agp3_stone"] = "b",
	["models/agp_power/agp3_bronze"] = "m",
	["models/agp_power/agp_ls_plate"] = "m",
	["models/agp_power/agp_gold"] = "t",
}
P.PaintMats = MATS

-- a material's name as it is stored: lower case, forward slashes, no "materials/" and no ".vmt"; nil if it is no plain name
function P.PaintTexNorm(t)
	if not isstring(t) or t == "" then return nil end
	t = string.lower(string.gsub(string.Trim(t), "\\", "/"))
	t = string.gsub(string.gsub(t, "^materials/", ""), "%.vmt$", "")
	if t == "" or #t > 120 or not string.match(t, "^[%w_%-%./]+$") or string.find(t, "..", 1, true) or string.sub(t, 1, 1) == "/" then return nil end
	return t
end
local texNorm = P.PaintTexNorm

-- a clean copy of a paint, or nil when it changes nothing
function P.PaintNorm(p)
	if not istable(p) then return nil end
	local q, any = {}, false
	for _, s in ipairs(P.PaintSurfaces) do
		local c = p[s]
		if isnumber(c) and c == c then q[s] = math.floor(math.Clamp(c, 0, 0xFFFFFF)) end
		local t = texNorm(p[s .. "t"])
		q[s .. "t"] = t
		local z = p[s .. "s"]
		if t and isnumber(z) and z == z then
			z = math.floor(math.Clamp(z, 1, #P.PaintSizes))
			if z ~= SIZE_DEFAULT then q[s .. "s"] = z end
		end
		if q[s] or t then any = true end
	end
	return any and q or nil
end

-- one surface as text ("" = unpainted): colour|size|texture
local function encode(p, s)
	if not p or not (p[s] or p[s .. "t"]) then return "" end
	return (p[s] and string.format("%06x", p[s]) or "") .. "|" .. (p[s .. "s"] or SIZE_DEFAULT) .. "|" .. (p[s .. "t"] or "")
end
function P.PaintKey(p)
	p = P.PaintNorm(p)
	if not p then return "" end
	return encode(p, "b") .. "/" .. encode(p, "m") .. "/" .. encode(p, "t")
end
function P.PaintSame(a, b) return P.PaintKey(a) == P.PaintKey(b) end

-- the paint of a part (nil = its own look), the same on server and client
function P.PaintOf(e)
	local p
	for _, s in ipairs(P.PaintSurfaces) do
		local str = e:GetNWString(NW[s], "")
		if str ~= "" then
			local c, z, t = string.match(str, "^(%x*)|(%d)|(.*)$")
			if c then
				p = p or {}
				p[s] = c ~= "" and tonumber(c, 16) or nil
				p[s .. "s"], p[s .. "t"] = tonumber(z), t ~= "" and t or nil
			end
		end
	end
	return P.PaintNorm(p)
end

-- the paintable materials of a model: { { number of the material, its name, its surface }, ... }, nil = none
local models = {}
function P.PaintSlots(e)
	if not IsValid(e) or e:IsPlayer() or e:IsWeapon() then return nil end
	local mdl = e:GetModel()
	if not mdl or string.sub(mdl, 1, 1) == "*" then return nil end
	local l = models[mdl]
	if l == nil then
		l = {}
		for i, n in ipairs(e:GetMaterials() or {}) do
			n = string.gsub(string.lower(string.gsub(n, "\\", "/")), "%.vmt$", "")
			if MATS[n] then l[#l + 1] = { i - 1, n, MATS[n] } end
		end
		if #l == 0 then l = false end
		models[mdl] = l
	end
	return l or nil
end

-- What a paint action makes of a part's paint. set: per surface s a mode set[s.."m"] (0 = keep what it has, 1 = this
-- look, 2 = the original look), the colour set[s.."c"] (nil = none), the texture set[s.."t"] (nil = its own), its size
function P.PaintMix(old, set)
	local p = table.Copy(old or {})
	for _, s in ipairs(P.PaintSurfaces) do
		local m = set[s .. "m"]
		if m == 1 then
			p[s], p[s .. "t"], p[s .. "s"] = set[s .. "c"], set[s .. "t"], set[s .. "s"]
		elseif m == 2 then
			p[s], p[s .. "t"], p[s .. "s"] = nil, nil, nil
		end
	end
	return P.PaintNorm(p)
end
P.PaintDefaultSet = { bm = 2, mm = 2, tm = 2 }

-- the settings on the wire (the context menu's window)
function P.PaintWriteSet(set)
	for _, s in ipairs(P.PaintSurfaces) do
		net.WriteUInt(set[s .. "m"] or 0, 2)
		net.WriteBool(set[s .. "c"] ~= nil)
		net.WriteUInt(set[s .. "c"] or 0, 24)
		net.WriteString(set[s .. "t"] or "")
		net.WriteUInt(set[s .. "s"] or SIZE_DEFAULT, 3)
	end
end
local function readSet()
	local set = {}
	for _, s in ipairs(P.PaintSurfaces) do
		set[s .. "m"] = net.ReadUInt(2)
		local has, c = net.ReadBool(), net.ReadUInt(24)
		set[s .. "c"] = has and c or nil
		set[s .. "t"] = texNorm(net.ReadString())
		set[s .. "s"] = net.ReadUInt(3)
	end
	return set
end

function P.PaintColorInt(r, g, b) return bit.bor(bit.lshift(math.Clamp(math.floor(r), 0, 255), 16), bit.lshift(math.Clamp(math.floor(g), 0, 255), 8), math.Clamp(math.floor(b), 0, 255)) end
function P.PaintIntColor(c) return bit.band(bit.rshift(c, 16), 255), bit.band(bit.rshift(c, 8), 255), bit.band(c, 255) end

-- "Same look for body and metal" (on at first): the metal takes the Body page's look; the trim always has its own page
function P.PaintLink(set)
	set.mm, set.mc, set.mt, set.ms = set.bm, set.bc, set.bt, set.bs
	return set
end
function P.PaintIsSame(p)
	return not p or (p.b == p.m and p.bt == p.mt and (p.bs or SIZE_DEFAULT) == (p.ms or SIZE_DEFAULT))
end

-- the tool's settings (client ConVars; the tool and the window share them)
P.PaintCV = {}
for _, s in ipairs(P.PaintSurfaces) do
	local c = "agp_power_paint_" .. s .. "_"
	P.PaintCV[s] = { mode = c .. "mode", r = c .. "r", g = c .. "g", b = c .. "b", tint = c .. "tint", tex = c .. "tex", size = c .. "size" }
end
P.PaintSameCV = "agp_power_paint_same"

-- a paint as settings: a list of { ConVar, value } (the tool's right click, the window's "Take")
function P.PaintAsSettings(paint)
	local out = { { P.PaintSameCV, P.PaintIsSame(paint) and "1" or "0" } }
	for _, s in ipairs(P.PaintSurfaces) do
		local cv = P.PaintCV[s]
		local c, t = paint and paint[s], paint and paint[s .. "t"]
		out[#out + 1] = { cv.mode, (c or t) and "1" or "2" }
		out[#out + 1] = { cv.tint, c and "1" or "0" }
		if c then
			local r, g, b = P.PaintIntColor(c)
			out[#out + 1] = { cv.r, tostring(r) }
			out[#out + 1] = { cv.g, tostring(g) }
			out[#out + 1] = { cv.b, tostring(b) }
		end
		out[#out + 1] = { cv.tex, t or "" }
		out[#out + 1] = { cv.size, tostring(paint and paint[s .. "s"] or SIZE_DEFAULT) }
	end
	return out
end

-- the server's rule: textures of the whole game (1) or only those of the material tool's list (0)
local cvAny = CreateConVar("agp_paint_textures", "1", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY), "PowerGrid paint: any texture of the game (1) or only the material tool's list (0)", 0, 1)
function P.PaintTexAllowed(t)
	if not t or cvAny:GetBool() then return true end
	for _, m in ipairs(list.Get("OverrideMaterials") or {}) do if texNorm(m) == t then return true end end
	return false
end

-- the sounds: the ones a player picked for the same tool in SpaceGrid (all from the game itself)
local SOUNDS = { one = { "player/sprayer.wav", 0.3 }, net = { "ambient/gas/steam2.wav", 0.5 },
	default = { "ambient/water/water_spray3.wav", 0.5 }, take = { "buttons/blip1.wav", 0.5 } }
function P.PaintPlay(pos, which)
	local s = SOUNDS[which]
	if s then sound.Play(s[1], pos, 65, 100, s[2]) end
end

if SERVER then
	-- give a part a paint (nil = its own look); true when that changed it
	function P.SetPaint(e, paint)
		if not P.PaintSlots(e) then return false end
		paint = P.PaintNorm(paint)
		if P.PaintSame(P.PaintOf(e), paint) then return false end
		for _, s in ipairs(P.PaintSurfaces) do e:SetNWString(NW[s], encode(paint, s)) end
		duplicator.ClearEntityModifier(e, "agp_paint")
		if paint then duplicator.StoreEntityModifier(e, "agp_paint", paint) end
		return true
	end
	-- (copies, saves, dupes from other players: cleaned, and this server's texture rule holds for them too)
	duplicator.RegisterEntityModifier("agp_paint", function(_, e, data)
		local p = P.PaintNorm(data)
		if not p then return end
		for _, s in ipairs(P.PaintSurfaces) do
			if not P.PaintTexAllowed(p[s .. "t"]) then p[s .. "t"], p[s .. "s"] = nil, nil end
		end
		P.SetPaint(e, p)
	end)

	-- whose part it is: prop protection when there is one, else only your own; admins any; parts without an owner anyone
	-- (the Connector tool's rule)
	local function mayPaint(ply, e)
		if game.SinglePlayer() or not IsValid(ply) or ply:IsAdmin() then return true end
		if e.CPPICanTool then return e:CPPICanTool(ply, "agp_power_paint") == true end
		local o = e.GetCreator and e:GetCreator()
		if not IsValid(o) then o = e.Owner end
		return not (isentity(o) and IsValid(o)) or o == ply
	end

	-- every part of a part's network: PowerGrid's own, or Spacebuild's when an admin chose that one (agp_power_use_rd 1)
	local function networkOf(e)
		if P.Active then return AGP.Power.PaintParts(e) end
		local RD = P.RD3()
		if not RD then return { e } end
		local function netOf(x) return x.IsNode and x.netid or (RD.GetEntityTable(x) or {}).network end
		local id, out = netOf(e), { e }
		if not id or id == 0 then return out end
		for _, x in ipairs(ents.GetAll()) do if x ~= e and P.PaintSlots(x) and netOf(x) == id then out[#out + 1] = x end end
		return out
	end

	-- a paint action on one part, or on every part of its network. Returns how many parts changed; one undo for all
	function P.PaintAction(ply, e, whole, set)
		if not P.PaintSlots(e) and not whole then
			P.Say(ply, "agp_pt_cant", "This part has nothing to paint.")
			return 0
		end
		if not whole and not mayPaint(ply, e) then
			P.Say(ply, "agp_msg_link_notyours", "That part belongs to another player.")
			return 0
		end
		set = table.Copy(set)
		local refused = false
		for _, s in ipairs(P.PaintSurfaces) do
			if set[s .. "m"] == 1 and set[s .. "t"] and not P.PaintTexAllowed(set[s .. "t"]) then
				set[s .. "t"], refused = nil, true
				if not set[s .. "c"] then set[s .. "m"] = 0 end   -- (nothing left of this look: the surface stays as it is)
			end
		end
		if refused then P.Say(ply, "agp_pt_tex_off", "This server allows only the material tool's textures.") end
		local targets = { e }
		if whole then targets = networkOf(e) end
		local before, n = {}, 0
		for _, x in ipairs(targets) do
			if P.PaintSlots(x) and mayPaint(ply, x) then
				local old = P.PaintOf(x)
				if P.SetPaint(x, P.PaintMix(old, set)) then
					n = n + 1
					before[n] = { x, old }
				end
			end
		end
		if n == 0 then return 0 end
		undo.Create("PowerGrid paint")
		undo.AddFunction(function()
			-- (all of them gone already: false, and the game undoes the one before instead)
			local any = false
			for _, b in ipairs(before) do if IsValid(b[1]) then P.SetPaint(b[1], b[2]) any = true end end
			return any
		end)
		undo.SetPlayer(ply)
		undo.SetCustomUndoText("Undone agp_power_paint.undo")   -- (the word in the player's language: agp_power_paint.lua)
		undo.Finish()
		return n
	end

	-- what the tool and the window both do on the server
	function P.PaintDo(ply, e, whole, set, pos)
		if (ply.AGPPaintNext or 0) > CurTime() then return false end
		ply.AGPPaintNext = CurTime() + 0.1
		local n = P.PaintAction(ply, e, whole, set)
		if n == 0 then return false end
		local default = set.bm == 2 and set.mm == 2 and set.tm == 2
		P.PaintPlay(pos or e:GetPos(), default and "default" or whole and "net" or "one")
		return true
	end
end

-- the context menu (hold C, right click a part): Paint ... opens a window with the tool's settings
properties.Add("agp_power_paint", {
	MenuLabel = "#agp_power_paint.prop",
	MenuIcon = "icon16/palette.png",
	Order = 1651,
	Filter = function(self, ent, ply)
		if not P.PaintSlots(ent) then return false end
		return gamemode.Call("CanProperty", ply, "agp_power_paint", ent) ~= false
	end,
	Action = function(self, ent) if P.OpenPaintWindow then P.OpenPaintWindow(self, ent) end end,
	-- (sent by the window: the part, whole network or not, the settings)
	Receive = function(self, _, ply)
		local e, whole = net.ReadEntity(), net.ReadBool()
		local set = readSet()
		if not IsValid(ply) or not IsValid(e) or not self:Filter(e, ply) then return end
		P.PaintDo(ply, e, whole, set)
	end,
})
