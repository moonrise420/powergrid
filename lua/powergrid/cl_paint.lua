-- PowerGrid: paint for the parts, the player's side (sh_paint.lua holds the paint itself): the materials a painted part is
-- drawn with, the preview of the aimed part, and the menu (the tool's panel and the context menu's window).
local P = PowerGrid
local function L(...) return P.L(...) end
local SIZE_DEFAULT = P.PaintSizeDefault
local texNorm = P.PaintTexNorm

-- What a colour is laid on: a light grey copy of each body material (a colour multiplies the texture, so on the dark
-- originals it came out near black), its bump map and shine. lift = 255 / the copy's mean brightness, so a lit part shows
-- the colour picked (A build script prints it)
local DIR = "models/agp_power/"
local BASE = {
	[DIR .. "agp3_stone"] = { id = "s", tex = DIR .. "agp3_stone_p", bump = DIR .. "agp3_stone_n", exp = "30", boost = "1.1", fres = "[0.25 0.5 1]", lift = 1.46 },
	[DIR .. "agp3_bronze"] = { id = "b", tex = DIR .. "agp3_bronze_p", bump = DIR .. "agp3_bronze_n", exp = "34", boost = "1.8", fres = "[0.5 0.75 1]", env = "[.05 .05 .05]", lift = 1.42 },
	[DIR .. "agp_ls_plate"] = { id = "p", tex = DIR .. "agp_ls_plate_p", bump = DIR .. "agp_ls_plate_n", exp = "34", boost = "1.8", fres = "[0.5 0.75 1]", env = "[.05 .05 .05]", lift = 1.48 },
	[DIR .. "agp_gold"] = { id = "g", tex = DIR .. "agp_gold_p", bump = DIR .. "agp_gold_n", exp = "42", boost = "3", fres = "[0.6 0.8 1]", env = "[.10 .10 .10]", lift = 1.36 },
}
local MAIN = { b = DIR .. "agp3_stone", m = DIR .. "agp3_bronze", t = DIR .. "agp_gold" }   -- (each surface's picture in the menu)

local made = {}
-- (light colours are lifted less, so the bright worn spots do not burn out to white)
local CAP = 1.35
local function lifted(r, g, b, lift)
	r, g, b = r / 255, g / 255, b / 255
	local k = math.min(lift, CAP / math.max(r, g, b, 0.001))
	return string.format("[%.4f %.4f %.4f]", r * k, g * k, b * k)
end
-- the shine of a body material, for a material table
local function shine(kv, d, bump)
	kv["$bumpmap"] = bump
	kv["$phong"], kv["$phongexponent"], kv["$phongboost"], kv["$phongfresnelranges"], kv["$phongtint"] = "1", d.exp, d.boost, d.fres, "[1 1 1]"
	if d.env then kv["$envmap"], kv["$envmaptint"], kv["$normalmapalphaenvmapmask"] = "env_cubemap", d.env, "1" end
	return kv
end

-- a colour on a body material ($color2 takes the colour as the picker gives it: the shader makes it linear itself)
local function colorName(mat, c)
	local d = BASE[mat]
	local name = "pgpaint_" .. d.id .. "_" .. string.format("%06x", c)
	if not made[name] then
		local r, g, b = P.PaintIntColor(c)
		made[name] = CreateMaterial(name, "VertexLitGeneric", shine({ ["$basetexture"] = d.tex, ["$color2"] = lifted(r, g, b, d.lift) }, d, d.bump))
	end
	return name
end

-- the picture and bump map of a game material (nil: none - not on this computer, a material without a picture, or one
-- drawn from a screen or effect picture: render targets, the missing-texture squares)
local srcCache = {}
local function realTex(tx)
	if not tx or tx:IsError() then return false end
	local n = string.lower(tx:GetName() or "")
	return n ~= "" and n ~= "error" and string.sub(n, 1, 4) ~= "_rt_" and string.sub(n, 1, 6) ~= "debug/" and string.sub(n, 1, 4) ~= "dev/"
end
function P.PaintTexSource(t)
	local c = srcCache[t]
	if c == nil then
		c = false
		local m = Material(t)
		if m and not m:IsError() then
			local b = m:GetTexture("$basetexture")
			if realTex(b) then
				local n = m:GetTexture("$bumpmap")
				c = { base = b:GetName(), bump = realTex(n) and n:GetName() or nil }
			end
		end
		srcCache[t] = c
	end
	return c or nil
end

-- A texture (with or without a colour): a model material made from the texture's picture, tiled by the size (the parts'
-- own textures cover about 48 units). A texture this computer does not have: the part's own look (with the colour, if any),
-- not the black and purple squares. PowerGrid's own body textures under a colour: their light copies, lifted as above
local function texName(mat, c, t, z)
	local src = P.PaintTexSource(t)
	if not src then return c and colorName(mat, c) or nil end
	local d = BASE[mat]
	local name = "pgpaint_" .. d.id .. "_t" .. util.CRC(t .. "|" .. (c or -1) .. "|" .. z)
	if made[name] then return name end
	local sc = 48 / P.PaintSizes[z]
	local tf = string.format("center 0 0 scale %g %g rotate 0 translate 0 0", sc, sc)
	local own = BASE[t]
	local r, g, b = 255, 255, 255
	if c then r, g, b = P.PaintIntColor(c) end
	local kv = { ["$basetexture"] = own and c and own.tex or src.base, ["$basetexturetransform"] = tf,
		["$color2"] = own and c and lifted(r, g, b, own.lift) or string.format("[%.4f %.4f %.4f]", r / 255, g / 255, b / 255) }
	if own then
		shine(kv, own, own.bump)
		kv["$bumptransform"] = tf
	elseif src.bump then
		kv["$bumpmap"], kv["$bumptransform"] = src.bump, tf
		kv["$phong"], kv["$phongexponent"], kv["$phongboost"], kv["$phongfresnelranges"] = "1", "24", "0.8", "[0.3 0.6 1]"
	end
	made[name] = CreateMaterial(name, "VertexLitGeneric", kv)
	return name
end

-- the material a body material is drawn with in a paint (nil: its own)
function P.PaintMaterialName(paint, mat)
	local s = P.PaintMats[mat]
	if not paint or not s then return nil end
	local t = paint[s .. "t"]
	if t then return texName(mat, paint[s], t, paint[s .. "s"] or SIZE_DEFAULT) end
	return paint[s] and colorName(mat, paint[s]) or nil
end

-- a model in a paint: the painted materials get theirs, the others stay. Also for a model a part draws itself
-- (the wind turbine's rotor): cheap to call every frame with the part's own key
function P.PaintModel(m, paint, key)
	key = key or P.PaintKey(paint)
	if (m.PGPaintKey or "") == key and (key == "" or m.PGPaintModel == m:GetModel()) then return end
	m.PGPaintKey, m.PGPaintModel = key, m:GetModel()
	for _, sl in ipairs(P.PaintSlots(m) or {}) do
		local n = P.PaintMaterialName(paint, sl[2])
		if n then m:SetSubMaterial(sl[1], "!" .. n) else m:SetSubMaterial(sl[1]) end
	end
end

-- the paint a part is drawn in (the preview of the aimed part wins)
local preview
local function apply(e)
	local paint
	if preview and preview.e == e then paint = preview.paint else paint = P.PaintOf(e) end
	P.PaintModel(e, paint)
	e.PGPaint = paint
end

-- Every part's networked strings are looked at about 7 times a second, a few parts each frame: the game tells the player's
-- side nothing when such a value changes (the hook EntityNetworkedVarChanged is only for the newer NW2 kind)
local NW = P.PaintNW
local parts, isPart, fresh, at, due = {}, {}, {}, 0, 0
hook.Add("NetworkEntityCreated", "PowerGrid.Paint", function(e) fresh[e] = true end)
for _, e in ipairs(ents.GetAll()) do fresh[e] = true end
hook.Add("Think", "PowerGrid.Paint", function()
	if next(fresh) then
		-- (new for this player, or sent anew - then its materials are the model's own again, whatever was set before)
		for e in pairs(fresh) do
			if IsValid(e) and P.PaintSlots(e) then
				e.PGPaintKey = nil
				if not isPart[e] then isPart[e] = true parts[#parts + 1] = e end
				apply(e)
			end
		end
		fresh = {}
	end
	due = math.min(due + #parts * RealFrameTime() * 7, #parts)
	while due >= 1 do
		due = due - 1
		at = at % #parts + 1
		local e = parts[at]
		if not IsValid(e) then
			isPart[e] = nil
			parts[at] = parts[#parts]
			parts[#parts] = nil
			due = math.min(due, #parts)
		else
			local b, m, t = e:GetNWString(NW.b, ""), e:GetNWString(NW.m, ""), e:GetNWString(NW.t, "")
			if (e.PGPb or "") ~= b or (e.PGPm or "") ~= m or (e.PGPt or "") ~= t or e.PGPaintKey ~= nil and e.PGPaintModel ~= e:GetModel() then
				e.PGPb, e.PGPm, e.PGPt = b, m, t
				apply(e)
			end
		end
	end
end)

-- the preview: the aimed part in the paint it would get (nil = none)
function P.SetPaintPreview(e, paint)
	if not IsValid(e) then e, paint = nil, nil end
	local old = preview
	if not old and not e then return end
	if old and old.e == e and P.PaintSame(old.paint, paint) then return end
	preview = e and { e = e, paint = paint } or nil
	if old and old.e ~= e and IsValid(old.e) then apply(old.e) end
	if e then apply(e) end
end
function P.PaintPreviewed() return preview and preview.e end

-- ---- the settings: the same controls in the tool's panel and in the context menu's window
local CV, SAMECV = P.PaintCV, P.PaintSameCV
local function cvInt(name) local cv = GetConVar(name) return cv and cv:GetInt() or 0 end
local function cvStr(name) local cv = GetConVar(name) return cv and cv:GetString() or "" end
function P.PaintSettings()
	local set = {}
	for _, s in ipairs(P.PaintSurfaces) do
		local cv = CV[s]
		set[s .. "m"] = math.Clamp(cvInt(cv.mode), 0, 2)
		set[s .. "c"] = cvInt(cv.tint) ~= 0 and P.PaintColorInt(cvInt(cv.r), cvInt(cv.g), cvInt(cv.b)) or nil
		set[s .. "t"] = texNorm(cvStr(cv.tex))
		set[s .. "s"] = math.Clamp(cvInt(cv.size), 1, #P.PaintSizes)
	end
	if cvInt(SAMECV) ~= 0 then P.PaintLink(set) end
	return set
end
-- (a look picked in the menu means "use it": the surface's mode goes to "paint")
local function chosen(s) if cvInt(CV[s].mode) ~= 1 then RunConsoleCommand(CV[s].mode, "1") end end

-- ---- the texture lists: PowerGrid's own, the material tool's (popular), the last used, and every texture of the game
local OWN = { "", DIR .. "agp3_stone", DIR .. "agp3_bronze", DIR .. "agp_ls_plate", DIR .. "agp_gold", DIR .. "agp_solar" }
local function texLabel(t) return t == "" and L("agp_pt_original", "Original look") or t end
local function popular()
	local out, seen = {}, {}
	for _, m in ipairs(list.Get("OverrideMaterials") or {}) do
		local t = texNorm(m)
		if t and not seen[t] then seen[t] = true out[#out + 1] = t end
	end
	return out
end
local RECENT_FILE = "powergrid_paint_recent.txt"
local recent
local function recentList()
	if not recent then
		recent = {}
		for _, t in ipairs(util.JSONToTable(file.Read(RECENT_FILE, "DATA") or "") or {}) do
			t = texNorm(t)
			if t then recent[#recent + 1] = t end
		end
	end
	return recent
end
local function remember(t)
	if not t or t == "" then return end
	local l = recentList()
	table.RemoveByValue(l, t)
	table.insert(l, 1, t)
	while #l > 40 do table.remove(l) end
	file.Write(RECENT_FILE, util.TableToJSON(l))
end

-- every material of the game (its files: the game's, mounted games', addons'): found folder by folder in the background,
-- a few milliseconds per frame, the first time the list is opened. Folders of screen pictures, icons and effects are left
-- out (no wall textures there).
local SKIP = { vgui = true, console = true, hud = true, gui = true, icon16 = true, icon32 = true, icon64 = true, spawnicons = true,
	effects = true, particle = true, particles = true, sprites = true, decals = true, overlays = true, skybox = true, tools = true,
	engine = true, pp = true, voice = true, debug = true, editor = true, perftest = true, sun = true }
local index = { list = {}, done = false, running = false }
P.PaintIndex = index
function P.PaintIndexStart()
	if index.running or index.done then return end
	index.running = true
	index.t0 = SysTime()
	local queue, qi, seen = { "materials/" }, 1, {}
	hook.Add("Think", "PowerGrid.PaintIndex", function()
		local t0 = SysTime()
		while SysTime() - t0 < 0.0015 do   -- (one folder can take 3-4 ms on its own)
			local dir = queue[qi]
			if not dir then
				hook.Remove("Think", "PowerGrid.PaintIndex")
				table.sort(index.list)
				index.running, index.done = false, true
				index.ms = (SysTime() - index.t0) * 1000
				return
			end
			qi = qi + 1
			local files, dirs = file.Find(dir .. "*", "GAME")
			for _, f in ipairs(files or {}) do
				if string.lower(string.sub(f, -4)) == ".vmt" then
					local t = texNorm(string.sub(dir, 11) .. string.sub(f, 1, -5))
					if t and not seen[t] then seen[t] = true index.list[#index.list + 1] = t end
				end
			end
			for _, d in ipairs(dirs or {}) do
				if not (dir == "materials/" and SKIP[string.lower(d)]) then queue[#queue + 1] = dir .. d .. "/" end
			end
		end
	end)
end

-- a texture's small picture (an unlit copy of its picture); a few made per frame, so a page of them does not stall
local thumbs, budgetFrame = {}, -1
local slowFrame = -1
--
--
--
--
local origins, games = {}, nil
function P.PaintTexOrigin(t)
	if not t or t == "" or string.sub(t, 1, 17) == "models/agp_power/" then return nil end
	local o = origins[t]
	if o == nil then
		o = false
		local p = "materials/" .. t .. ".vmt"
		if not file.Exists(p, "MOD") and not file.Exists(p, "hl2") then
			if not games then
				games = {}
				for _, g in ipairs(engine.GetGames() or {}) do
					if g.mounted and g.folder ~= "hl2" then games[#games + 1] = g end
				end
			end
			for _, g in ipairs(games) do
				if file.Exists(p, g.folder) then o = g.title break end
			end
			if not o and file.Exists(p, "THIRDPARTY") then o = "" end
		end
		origins[t] = o
	end
	return o or nil
end
-- the hint for such a texture (nil: everyone has it)
local function needText(t)
	local o = P.PaintTexOrigin(t)
	if not o then return nil end
	return o == "" and L("agp_pt_needs_addon", "Others need the addon this comes from") or string.format(L("agp_pt_needs", "Others need %s to see this"), o)
end
P.PaintNeedText = needText
-- The same for a picture in the list, spread over frames: where a texture comes from takes a few file lookups, and a
-- page of 120 pictures asked all at once stalled a frame for 75-150 ms (measured). A frame looks up at most 1 ms
-- worth; a picture not yet known shows its mark a moment later. Returns the hint, false (none) or nil (not yet).
local needFrame, needUsed = 0, 0
local function needTextSoon(t)
	if origins[t] ~= nil or t == "" or string.sub(t, 1, 17) == "models/agp_power/" then return needText(t) or false end
	local f = FrameNumber()
	if f ~= needFrame then needFrame, needUsed = f, 0 end
	if needUsed > 0.001 then return nil end
	local t0 = SysTime()
	local r = needText(t) or false
	needUsed = needUsed + (SysTime() - t0)
	return r
end

local function thumbOf(t)
	local v = thumbs[t]
	if v ~= nil then return v or nil end
	-- One new picture a frame, and none in the frame after a slow one: the game reads each texture from disk the first
	-- time (measured: 10-30 ms each, three in one frame stalled it for 58 ms when the "All" list opened)
	local f = FrameNumber()
	if f == budgetFrame or f == slowFrame then return nil end
	budgetFrame = f
	local t0 = SysTime()
	local src = P.PaintTexSource(t)
	v = src and CreateMaterial("pgthumb_" .. util.CRC(t), "UnlitGeneric", { ["$basetexture"] = src.base, ["$vertexcolor"] = "1" }) or false
	if SysTime() - t0 > 0.008 then slowFrame = f + 1 end
	thumbs[t] = v
	return v or nil
end
-- a surface's own look as a picture: its light copy under a colour, else its own
local function ownThumb(s, tinted)
	local key = "own:" .. s .. (tinted and "p" or "")
	if thumbs[key] == nil then
		thumbs[key] = CreateMaterial("pgthumb_" .. key:gsub("%W", "_"), "UnlitGeneric", { ["$basetexture"] = tinted and BASE[MAIN[s]].tex or MAIN[s], ["$vertexcolor"] = "1" })
	end
	return thumbs[key]
end

-- The C menu's window draws itself (dark, light text), whatever Derma skin the player has, and so do the drop-downs, fields
-- and tabs in the tool's panel: with some dark skins a drop-down was a white field with white text, a field black on black
local WC = {
	bg = Color(14, 20, 30, 245), bar = Color(24, 32, 46, 255), field = Color(10, 14, 22, 255), edge = Color(44, 70, 110, 255),
	button = Color(36, 52, 76, 255), hover = Color(52, 80, 118, 255), accent = Color(56, 150, 240, 255),
	text = Color(225, 235, 245, 255), dim = Color(150, 165, 185, 255),
}
local function darkField(p)
	p.PGField, p.AGPStyled = true, true   -- (AGPStyled: AGP.FitTexts leaves its look alone)
	p.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, self.Hovered and WC.hover or WC.field)
		surface.SetDrawColor((self.HasFocus and self:HasFocus() or self.Hovered) and WC.accent or WC.edge)
		surface.DrawOutlinedRect(0, 0, w, h)
		if self.DrawTextEntryText then
			if self:GetText() == "" and self.GetPlaceholderText and self:GetPlaceholderText() then
				draw.SimpleText(self:GetPlaceholderText(), "DermaDefault", 5, h / 2, WC.dim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end
			self:DrawTextEntryText(WC.text, WC.accent, WC.text)
		end
	end
	if p.SetTextColor then p:SetTextColor(WC.text) end
end
local function darkButton(b)
	b:SetTextColor(WC.text)
	b.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, (self.Depressed or self.PGOn) and WC.accent or self.Hovered and WC.hover or WC.button)
	end
end
local function darkCombo(cb)
	darkField(cb)
	local open = cb.OpenMenu
	cb.OpenMenu = function(self, ...)
		open(self, ...)
		local m = self.Menu
		if not IsValid(m) then return end
		m.Paint = function(_, w, h) draw.RoundedBox(4, 0, 0, w, h, WC.bar) end
		for _, o in ipairs(m:GetCanvas():GetChildren()) do
			if o.SetTextColor then
				o:SetTextColor(WC.text)
				o.Paint = function(self2, w, h) if self2.Hovered then draw.RoundedBox(4, 0, 0, w, h, WC.hover) end end
			end
		end
	end
end
-- a label: light on the window, the skin's dark text in the tool's panel
local function label(parent, text, dark, bold)
	local l = vgui.Create("DLabel", parent)
	l:SetText(text)
	l:SetFont(bold and "DermaDefaultBold" or "DermaDefault")
	if dark then l:SetTextColor(WC.text) else l:SetDark(true) end
	return l
end
-- (a note in the tool's panel: on a dark strip, orange on a light skin's grey was hard to read)
local function noteStrip(l)
	l.AGPDark = true   -- (AGP.FitTexts darkens coloured text on a light page: this one stands on dark ground)
	l:SetTextInset(6, 0)
	l.Paint = function(self, w, h)
		if self:GetText() ~= "" then draw.RoundedBox(4, 0, 0, w, h, WC.bar) end
		return false
	end
end
-- a drop-down that follows a ConVar (the tool's right click and the window's "take" change them)
local function cvCombo(parent, cvName, choices)
	local cb = vgui.Create("DComboBox", parent)
	for k, text in ipairs(choices) do cb:AddChoice(text, k, cvInt(cvName) == choices.base + k - 1) end
	cb.OnSelect = function(_, idx) RunConsoleCommand(cvName, tostring(choices.base + idx - 1)) end
	local baseThink = cb.Think
	cb.Think = function(self)
		if baseThink then baseThink(self) end
		local v = math.Clamp(cvInt(cvName) - choices.base + 1, 1, #choices)
		if self.PGShown ~= v then
			self.PGShown = v
			self:ChooseOptionID(v)
		end
	end
	darkCombo(cb)
	return cb
end

-- one surface's page: the look (keep / paint / original), a preview of it, the colour, the textures and their size.
-- wide: two columns (the C menu's window), else one under the other (the tool's panel). dark: the window's own look.
local PAGE = 120   -- (pictures shown at once; "more" shows the next ones)
local function surfacePage(parent, s, wide, dark)
	local page = vgui.Create("DPanel", parent)
	page:SetPaintBackground(false)
	-- (with "Same look for body and metal" on, the metal takes the Body page's look: a line on the Metal page says so, its
	-- own controls below it are dimmed and do nothing)
	local note
	if s == "m" then
		note = label(page, L("agp_pt_same_on", "Same look is on: the Body page is used"), dark, true)
		note:Dock(TOP)
		note:SetTall(wide and 20 or 32)
		note:SetWrap(not wide)   -- (the tool's panel is narrow: two lines)
		note:SetTextColor(Color(255, 150, 40))
		if not dark then noteStrip(note) end
	end
	local body = page
	if note then
		body = vgui.Create("DPanel", page)
		body:SetPaintBackground(false)
		body:Dock(FILL)
	end
	local left, right = body, body
	if wide then
		left = vgui.Create("DPanel", body)
		left:SetPaintBackground(false)
		left:Dock(LEFT)
		left:SetWide(250)
		left:DockMargin(0, 0, 8, 0)
		right = vgui.Create("DPanel", body)
		right:SetPaintBackground(false)
		right:Dock(FILL)
	end
	if note then
		page.Think = function(self)
			local same = cvInt(SAMECV) ~= 0
			if self.PGSame ~= same then
				self.PGSame = same
				note:SetVisible(same)
				body:SetAlpha(same and 70 or 255)
				body:SetMouseInputEnabled(not same)
				self:InvalidateLayout()
			end
		end
	end
	local function row(p, h, parentPanel)
		p:SetParent(parentPanel)
		p:Dock(TOP)
		p:DockMargin(0, 2, 0, 2)
		p:SetTall(h)
		return p
	end
	local function tinted() return cvInt(CV[s].tint) ~= 0 end
	local function color() return Color(cvInt(CV[s].r), cvInt(CV[s].g), cvInt(CV[s].b)) end

	-- the look: keep / paint / original
	row(cvCombo(nil, CV[s].mode, { base = 0, L("agp_pt_keep", "Keep"), L("agp_pt_paint", "Paint"), L("agp_pt_original", "Original look") }), 22, left)
	-- the preview: the look a click gives, with the texture's name
	local pv = row(vgui.Create("DPanel"), 64, left)
	pv.Paint = function(self, w, h)
		local t = texNorm(cvStr(CV[s].tex))
		local c = tinted() and color() or color_white
		local m = t and thumbOf(t) or (not t and ownThumb(s, tinted())) or nil
		surface.SetDrawColor(dark and WC.field or Color(40, 40, 40))
		surface.DrawRect(0, 0, h, h)
		if m then
			surface.SetMaterial(m)
			surface.SetDrawColor(c)
			surface.DrawTexturedRect(2, 2, h - 4, h - 4)
		end
		local name = texLabel(t or "")
		if #name > 34 then name = "..." .. string.sub(name, -31) end
		-- (in the tool's panel the player's own menu skin says whether text is light or dark)
		local text = dark and WC.text or (self:GetSkin().Colours.Label or {}).Dark or Color(30, 30, 30)
		draw.SimpleText(name, "DermaDefault", h + 8, h / 2 - 8, text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		local z = P.PaintSizes[math.Clamp(cvInt(CV[s].size), 1, #P.PaintSizes)]
		draw.SimpleText(t and (L("agp_pt_size", "Tile size") .. ": " .. z) or "", "DermaDefault", h + 8, h / 2 + 8, dark and WC.dim or text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
	-- (a texture others may not have: which game or addon they need - else they see the part's own look)
	local need = row(label(nil, "", dark), 30, left)
	need:SetWrap(true)
	need:SetTextColor(Color(255, 170, 60))
	if not dark then noteStrip(need) end
	need.Think = function(self)
		local txt = needText(texNorm(cvStr(CV[s].tex))) or ""
		if self:GetText() ~= txt then self:SetText(txt) end
	end
	-- the colour: on / off, and the mixer
	local tint = row(vgui.Create("DCheckBoxLabel"), 18, left)
	tint:SetText(L("agp_pt_color", "Colour"))
	tint:SetConVar(CV[s].tint)
	if dark then tint:SetTextColor(WC.text) else tint:SetDark(true) end
	local mix = row(vgui.Create("DColorMixer"), wide and 196 or 170, left)
	mix:SetPalette(true)
	mix:SetAlphaBar(false)
	mix:SetWangs(true)
	mix:SetConVarR(CV[s].r)
	mix:SetConVarG(CV[s].g)
	mix:SetConVarB(CV[s].b)
	for _, w in ipairs({ mix.txtR, mix.txtG, mix.txtB }) do if IsValid(w) then darkField(w) end end
	-- (picking a colour means painting with it: colour on, mode "paint". Only when the player works the mixer - it also
	-- says "changed" when it takes its colour from the ConVars, e.g. as it opens: that happens in its ConVarThink)
	local baseCVT = mix.ConVarThink
	mix.ConVarThink = function(self)
		self.PGSync = true
		baseCVT(self)
		self.PGSync = nil
	end
	mix.ValueChanged = function(self)
		if self.PGSync then return end
		if not tinted() then RunConsoleCommand(CV[s].tint, "1") end
		chosen(s)
	end
	-- the size of the texture's tiles
	local sizes = { base = 1 }
	for k, z in ipairs(P.PaintSizes) do sizes[k] = L("agp_pt_size", "Tile size") .. ": " .. z end
	row(cvCombo(nil, CV[s].size, sizes), 22, left)

	-- the textures: a row of lists, a search field, the pictures
	local tabs = row(vgui.Create("DPanel"), 24, right)
	tabs:SetPaintBackground(false)
	local search = row(vgui.Create("DTextEntry"), 22, right)
	search:SetPlaceholderText(L("agp_pt_search", "Search textures ..."))
	search:SetUpdateOnType(true)
	darkField(search)
	local status = row(label(nil, "", dark), 16, right)
	local scroll = vgui.Create("DScrollPanel", right)
	if wide then scroll:Dock(FILL) else row(scroll, 230, right) end
	local grid = vgui.Create("DIconLayout", scroll)
	grid:Dock(TOP)   -- (it grows with its pictures, the list scrolls; docked to fill, it stayed two rows high)
	grid:SetSpaceX(4)
	grid:SetSpaceY(4)
	local cat, shown, results = "own", PAGE, {}

	local function tile(t)
		local b = grid:Add("DButton")
		b:SetText("")
		b:SetSize(t == "" and 120 or 58, 58)
		local nt = needTextSoon(t)
		b:SetTooltip(texLabel(t) .. (nt and ("\n" .. nt) or ""))
		-- (each picture as the texture is - under a dark colour most of them could not be told apart; the colour with
		-- the chosen texture shows in the preview above and on the part itself)
		b.Paint = function(self, w, h)
			local m = t == "" and ownThumb(s, false) or thumbOf(t)
			surface.SetDrawColor(dark and WC.field or Color(40, 40, 40))
			surface.DrawRect(0, 0, w, h)
			if m then
				surface.SetMaterial(m)
				surface.SetDrawColor(color_white)
				surface.DrawTexturedRect(2, 2, w - 4, h - 4)
			elseif thumbs[t] == false and t ~= "" then
				-- (a material without a picture of its own - water, a patch of another: it would only paint the part's own look)
				self:Remove()
				table.RemoveByValue(results, t)
				if page.PGStatus then page.PGStatus() end
				timer.Simple(0, function() if IsValid(grid) then grid:Layout() end end)
				return
			end
			if nt == nil then   -- (where it comes from: looked up when a frame has time, see needTextSoon)
				nt = needTextSoon(t)
				if nt then self:SetTooltip(texLabel(t) .. "\n" .. nt) end
			end
			if nt then   -- (an orange corner: others may not have it)
				surface.SetDrawColor(255, 150, 40)
				draw.NoTexture()
				surface.DrawPoly({ { x = w - 16, y = 2 }, { x = w - 2, y = 2 }, { x = w - 2, y = 16 } })
			end
			local on = (texNorm(cvStr(CV[s].tex)) or "") == t
			if on or self.Hovered then
				surface.SetDrawColor(on and WC.accent or WC.hover)
				surface.DrawOutlinedRect(0, 0, w, h, on and 3 or 2)
			end
			if t == "" then
				surface.SetDrawColor(0, 0, 0, 170)
				surface.DrawRect(3, h - 19, w - 6, 16)
				draw.SimpleText(L("agp_pt_original", "Original look"), "DermaDefault", w / 2, h - 11, WC.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
		end
		b.DoClick = function()
			RunConsoleCommand(CV[s].tex, t)
			if t == "" and cvInt(CV[s].tint) == 0 then
				RunConsoleCommand(CV[s].mode, "2")   -- (no texture and no colour: the original look)
			else
				chosen(s)
			end
			remember(t)
		end
		return b
	end
	local more
	local function fill()
		grid:Clear()
		for k = 1, math.min(#results, shown) do tile(results[k]) end
		if #results > shown then
			more = grid:Add("DButton")
			more:SetText(L("agp_pt_more", "Show more"))
			more:SetSize(120, 58)
			darkButton(more)
			more.DoClick = function() shown = shown + PAGE fill() end
		end
		grid:Layout()
	end
	local function refresh()
		local src
		if cat == "own" then src = OWN
		elseif cat == "popular" then src = popular()
		elseif cat == "recent" then src = recentList()
		else
			P.PaintIndexStart()
			src = index.list
		end
		local words = string.Explode(" ", string.lower(string.Trim(search:GetValue() or "")))
		results = {}
		for _, t in ipairs(src) do
			local ok = true
			for _, w in ipairs(words) do if w ~= "" and not string.find(t, w, 1, true) then ok = false break end end
			if ok then results[#results + 1] = t end
		end
		shown = PAGE
		fill()
		page.PGStatus()
	end
	page.PGStatus = function()
		if cat == "all" and not index.done then
			status:SetText(string.format(L("agp_pt_indexing", "Finding the game's textures ... %s"), #index.list))
		else
			status:SetText(#results == 0 and L("agp_pt_none_found", "Nothing found") or string.format(L("agp_pt_found", "%s textures"), #results))
		end
	end
	-- (typing: the list is made anew once the player pauses, not at every letter)
	search.OnValueChange = function() page.PGSearchDue = RealTime() + 0.25 end
	local btns = {}
	for k, c in ipairs({ { "own", "PowerGrid" }, { "popular", L("agp_pt_cat_popular", "Popular") }, { "recent", L("agp_pt_cat_recent", "Recent") }, { "all", L("agp_pt_cat_all", "All") } }) do
		local b = vgui.Create("DButton", tabs)
		b:SetText(c[2])
		b:Dock(LEFT)
		b:DockMargin(0, 0, 3, 0)
		b:SetWide(wide and 86 or 64)
		darkButton(b)
		b.DoClick = function()
			cat = c[1]
			for _, o in ipairs(btns) do o.PGOn = o == b end
			refresh()
		end
		btns[k] = b
	end
	btns[1].PGOn = true
	if not wide then   -- (the tool's panel is narrow and its width is the player's: each button as wide as its word needs, the rest shared)
		tabs.PerformLayout = function(_, w)
			local tw, sum = {}, 0
			surface.SetFont("DermaDefault")
			for k, b in ipairs(btns) do tw[k] = surface.GetTextSize(b:GetText()) sum = sum + tw[k] end
			local rest = math.max(0, (w - 3 * #btns - sum) / #btns)
			for k, b in ipairs(btns) do b:SetWide(math.floor(tw[k] + rest)) end
		end
	end
	-- (while the whole game is searched, the list grows: shown anew every second)
	local baseThink = page.Think
	page.Think = function(self)
		if baseThink then baseThink(self) end
		if self.PGSearchDue and self.PGSearchDue < RealTime() then
			self.PGSearchDue = nil
			refresh()
		end
		if cat == "all" and (index.running or self.PGWasRunning) and (self.PGNext or 0) < RealTime() then
			self.PGNext = RealTime() + 1
			self.PGWasRunning = index.running
			refresh()
		end
	end
	refresh()
	page.PGRefresh = refresh
	return page
end

-- the surfaces as tabs
local SURFACE = { b = function() return L("agp_pt_body", "Body") end, m = function() return L("agp_pt_metal", "Metal") end,
	t = function() return L("agp_pt_trim", "Trim") end }
local function surfaceSheet(parent, wide, dark)
	local sheet = vgui.Create("DPropertySheet", parent)
	for _, s in ipairs(P.PaintSurfaces) do
		local page = surfacePage(sheet, s, wide, dark)
		local tab = sheet:AddSheet(SURFACE[s](), page)
		if tab and IsValid(tab.Tab) then
			tab.Tab:SetTextColor(WC.text)
			tab.Tab.Paint = function(self, w, h) draw.RoundedBoxEx(4, 0, 0, w, h, self:IsActive() and (dark and WC.button or WC.accent) or WC.bar, true, true, false, false) end
		end
	end
	if dark then sheet.Paint = function(_, w, h) draw.RoundedBox(4, 0, 20, w, h - 20, WC.bar) end end
	return sheet
end

-- The tool's panel. Its controls are made once the panel has its width: the pass that fits texts to a page (cl_skin.lua)
-- squeezed the check box's label into a few pixels when it ran on this page before that.
function P.PaintControls(form)
	local box = vgui.Create("DPanel", form)
	box:SetPaintBackground(false)
	box:SetTall(702)
	form:AddItem(box)
	P.PaintPanel = box
	box.Think = function(self)
		if self:GetWide() < 150 then return end
		self.Think = nil
		local same = vgui.Create("DCheckBoxLabel", self)
		same:SetText(L("agp_pt_same", "Same look for body and metal"))
		same:SetDark(true)
		same:SetConVar(SAMECV)
		same:Dock(TOP)
		same:DockMargin(0, 0, 0, 8)
		surfaceSheet(self, false, false):Dock(FILL)
	end
end

-- the context menu's window: the settings, then what they go on: this part / its whole network / the original look / take
function P.OpenPaintWindow(prop, e)
	if not P.PaintSlots(e) then return end
	if IsValid(P.PaintFrame) then P.PaintFrame:Remove() end
	local f = vgui.Create("DFrame")
	P.PaintFrame = f
	f:SetTitle(L("agp_pt_window", "Paint") .. ": " .. L(e.AGPNameKey or "", e.PrintName or e:GetClass()))
	-- (movable and resizable; it opens where it was last left, at its last size - the first time beside the mouse)
	local W, H = math.min(680, ScrW() - 20), math.min(600, ScrH() - 20)
	local x, y
	local was = string.Explode(" ", cookie.GetString("powergrid_paintwin", ""))
	if #was == 4 then
		W, H = math.Clamp(tonumber(was[3]) or W, 540, ScrW()), math.Clamp(tonumber(was[4]) or H, 540, ScrH())
		x, y = math.Clamp(tonumber(was[1]) or 0, 0, ScrW() - W), math.Clamp(tonumber(was[2]) or 0, 0, ScrH() - H)
	else
		local mx, my = input.GetCursorPos()
		x, y = math.Clamp(mx + 16, 0, ScrW() - W), math.Clamp(my - H / 2, 0, ScrH() - H)
	end
	f:SetSize(W, H)
	f:SetPos(x, y)
	f:SetSizable(true)
	f:SetMinWidth(math.min(540, ScrW()))    -- (smaller, the palette and the tile size were cut off)
	f:SetMinHeight(math.min(540, ScrH()))
	f:SetScreenLock(true)
	f:MakePopup()
	-- (its own look; no minimise / maximise buttons - they did nothing)
	f.btnMinim:SetVisible(false)
	f.btnMaxim:SetVisible(false)
	f.lblTitle:SetTextColor(WC.text)
	f.Paint = function(_, w, h)
		draw.RoundedBox(6, 0, 0, w, h, WC.bg)
		draw.RoundedBoxEx(6, 0, 0, w, 24, WC.bar, true, true, false, false)
	end
	local function send(whole, set)
		if not IsValid(e) then return end
		prop:MsgStart()
		net.WriteEntity(e)
		net.WriteBool(whole)
		P.PaintWriteSet(set or P.PaintSettings())
		prop:MsgEnd()
	end
	local bottom = vgui.Create("DPanel", f)
	bottom:SetPaintBackground(false)
	bottom:Dock(BOTTOM)
	bottom:SetTall(56)
	bottom:DockMargin(0, 4, 0, 0)
	local rows = {}
	local function buttons(by, defs)
		local btns = {}
		for _, d in ipairs(defs) do
			local b = vgui.Create("DButton", bottom)
			b:SetText(d[1])
			darkButton(b)
			b.DoClick = d[2]
			btns[#btns + 1] = b
		end
		rows[#rows + 1] = { y = by, list = btns }
	end
	-- (the buttons share the window's width, whatever its size)
	bottom.PerformLayout = function(self, bw)
		for _, r in ipairs(rows) do
			local n = #r.list
			local w = math.floor((bw - (n - 1) * 4) / n)
			for k, b in ipairs(r.list) do
				b:SetPos((k - 1) * (w + 4), r.y)
				b:SetSize(k == n and bw - (k - 1) * (w + 4) or w, 24)
			end
		end
	end
	buttons(0, {
		{ L("agp_pt_this_part", "This part"), function() send(false) end },
		{ L("agp_pt_net", "Whole network"), function() send(true) end },
	})
	buttons(28, {
		{ L("agp_pt_default_part", "Original: this part"), function() send(false, P.PaintDefaultSet) end },
		{ L("agp_pt_default_net", "Original: network"), function() send(true, P.PaintDefaultSet) end },
		{ L("agp_pt_take", "Take this part's paint"), function()
			if not IsValid(e) then return end
			P.PaintPlay(LocalPlayer():GetPos(), "take")
			for _, c in ipairs(P.PaintAsSettings(P.PaintOf(e))) do RunConsoleCommand(c[1], c[2]) end
		end },
	})
	local same = vgui.Create("DCheckBoxLabel", f)
	same:Dock(TOP)
	same:DockMargin(2, 2, 0, 4)
	same:SetText(L("agp_pt_same", "Same look for body and metal"))
	same:SetConVar(SAMECV)
	same:SetTextColor(WC.text)
	local sheet = surfaceSheet(f, true, true)
	sheet:Dock(FILL)
	-- the part the window is for, in the paint it would get, while the window is open
	local baseThink = f.Think
	f.Think = function(self)
		baseThink(self)
		if not IsValid(e) then self:Remove() return end
		P.SetPaintPreview(e, P.PaintMix(P.PaintOf(e), P.PaintSettings()))
	end
	f.OnRemove = function(self)
		P.SetPaintPreview(nil)
		local px, py = self:GetPos()
		cookie.Set("powergrid_paintwin", ("%d %d %d %d"):format(px, py, self:GetWide(), self:GetTall()))
	end
end
