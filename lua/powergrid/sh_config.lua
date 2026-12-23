-- PowerGrid: settings, and which network runs.
--   agp_power_mode     0 = off (free energy), 1 = manual (link tool, nodes), 2 = automatic (welded parts share), 3 = mix
--   agp_power_use_rd   0 = PowerGrid's own network, also with Spacebuild installed (default), 1 = Spacebuild's Resource
--                      Distribution when it is installed (before, that was the default as agp_power_backend 0) (the convar
-- names stay as they were inside Ascension Gates, so server configs keep working) Decided
-- once at start: a change needs a map change.
local FLAGS = { FCVAR_ARCHIVE, FCVAR_REPLICATED }
local cvMode = CreateConVar("agp_power_mode", "1", FLAGS, "PowerGrid: 0 = off (free energy), 1 = manual (link tool), 2 = automatic (welded parts share), 3 = mix", 0, 3)
-- (PowerGrid always uses its own network, also with Spacebuild installed): a player's ZPMs gave no power with Spacebuild
-- installed, because PowerGrid then handed every part to Spacebuild's Resource Distribution. Its own network is the
-- default now. The old setting agp_power_backend is not read any more (servers kept a saved 0 = the old way); it is
-- still created so old configs and scripts that set it find it. Spacebuild's network only on purpose:
local cvUseRD = CreateConVar("agp_power_use_rd", "0", FLAGS, "PowerGrid: 0 = always PowerGrid's own network (default), 1 = Spacebuild's Resource Distribution when it is installed", 0, 1)
CreateConVar("agp_power_backend", "1", FLAGS, "PowerGrid: no longer used (see agp_power_use_rd)", 0, 1)
if SERVER and not ConVarExists("agp_blackhole_cache_everyone") then
	CreateConVar("agp_blackhole_cache_everyone", "0", { FCVAR_ARCHIVE }, "PowerGrid: 1 = every player may spawn the Black Hole Cache (default: admins only)")
end

-- Spacebuild / CAF Resource Distribution (or Environments) installed? Looked up by its tool files, so it works
-- whichever addon loads first.
local function rdInstalled()
	if Environments or Dev_Link or rd3_dev_link then return true end
	for _, f in ipairs({ "weapons/gmod_tool/environments_tool_base.lua", "weapons/gmod_tool/stools/dev_link.lua", "weapons/gmod_tool/stools/rd3_dev_link.lua" }) do
		if file.Exists(f, "LUA") then return true end
	end
	return false
end

PowerGrid.SpacebuildInstalled = rdInstalled()
-- Spacebuild's Resource Distribution carries the energy instead of us (only when an admin chose it: agp_power_use_rd 1)
PowerGrid.UseSpacebuildRD = PowerGrid.SpacebuildInstalled and cvUseRD:GetInt() == 1
-- our own network runs (else: Spacebuild's Resource Distribution, or free energy when the mode is 0)
PowerGrid.Active = cvMode:GetInt() > 0 and not PowerGrid.UseSpacebuildRD

-- "a, b ,c" -> { "a", "b", "c" } (trimmed, empty parts left out)
function PowerGrid.Split(s, sep)
	local out = {}
	for _, part in ipairs(string.Explode(sep, tostring(s or ""))) do
		part = string.Trim(part)
		if part ~= "" then out[#out + 1] = part end
	end
	return out
end

-- CAF Resource Distribution, when it carries the energy instead of us
function PowerGrid.RD3()
	if PowerGrid.Active or not PowerGrid.UseSpacebuildRD then return nil end
	return CAF and CAF.GetAddon and CAF.GetAddon("Resource Distribution") or nil
end

-- spawn tab: the parts in groups and order. Other addons add theirs: PowerGrid.AddSpawn(class, group, order, cmd)
-- (cmd: their own spawn command, for entities that are not Spawnable, e.g. Ascension Gates' "cap_spawnsent")
PowerGrid.Groups = {
	{ id = "generators", key = "agp_grp_generators", name = "Generators" },
	{ id = "storage", key = "agp_grp_storage", name = "Energy storage" },
	{ id = "network", key = "agp_grp_network", name = "Network" },
	{ id = "displays", key = "agp_grp_displays", name = "Displays" },
	{ id = "tanks", key = "agp_grp_tanks", name = "Resource tanks" },
	{ id = "lifesupport", key = "agp_grp_lifesupport", name = "Life support" },
	{ id = "other", key = "agp_grp_other", name = "Other" },
}
PowerGrid.Spawn = PowerGrid.Spawn or {}
-- classes listed here are hidden (not finished);: the terraformer is released (its last failing test was a test mistake);:
-- the heavy water extractor is released with its own model
PowerGrid.UnfinishedDevices = {}   -- the fuel cell is released (model checked in the game)
function PowerGrid.AddSpawn(class, group, order, cmd)
	if PowerGrid.UnfinishedDevices[class] then return end
	PowerGrid.Spawn[class] = { group = group or "other", order = order or 500, cmd = cmd }
end
for i, c in ipairs({ "agp_solar_small", "agp_solar_large", "agp_wind_turbine", "agp_hydro_generator", "agp_steam_turbine", "agp_fusion_reactor", "agp_heavy_water_extractor" }) do PowerGrid.AddSpawn(c, "generators", 100 + i) end
for i, c in ipairs({ "agp_cell_xs", "agp_cell_small", "agp_cell_medium", "agp_cell_large", "agp_cell_xl" }) do PowerGrid.AddSpawn(c, "storage", 100 + i) end
for i, c in ipairs({ "agp_power_node_xs", "agp_power_node_small", "agp_power_node_medium", "agp_power_node_large", "agp_power_pump" }) do PowerGrid.AddSpawn(c, "network", 100 + i) end
for i, c in ipairs({ "agp_display_small", "agp_display_large" }) do PowerGrid.AddSpawn(c, "displays", 100 + i) end
for i, c in ipairs({ "agp_tank_xs", "agp_tank_small", "agp_tank_medium", "agp_tank_large", "agp_tank_xl" }) do PowerGrid.AddSpawn(c, "tanks", 100 + i) end
for i, c in ipairs({ "agp_ls_core", "agp_suit_dispenser", "agp_air_compressor", "agp_water_pump", "agp_water_splitter", "agp_fuel_cell", "agp_ram_scoop",
	"agp_ls_heater_small", "agp_ls_heater", "agp_ls_heater_large", "agp_ls_heater_xl",
	"agp_ls_cooler_small", "agp_ls_cooler", "agp_ls_cooler_large", "agp_ls_cooler_xl",
	-- the rest of what Spacebuild's life support had
	"agp_env_probe", "agp_hydroponics_small", "agp_hydroponics_large", "agp_gravity_regulator", "agp_terraformer" }) do PowerGrid.AddSpawn(c, "lifesupport", 100 + i) end

-- (yes to light / normal / heavy from the Suit Dispenser): what each suit holds (air, energy, coolant: times a
-- normal suit), how fast its wearer walks and runs, and how much damage gets through. Shift+E on a dispenser picks
-- the suit it gives, E puts it on (see LS.Refill). Only while PowerGrid's life support runs.
PowerGrid.SuitTiers = {
	light = { cap = 0.5, speed = 1.15, hurt = 1 },
	normal = { cap = 1, speed = 1, hurt = 1 },
	heavy = { cap = 2, speed = 0.8, hurt = 0.8 },
}
PowerGrid.SuitTierOrder = { "light", "normal", "heavy" }
function PowerGrid.SuitTier(p)
	local t = IsValid(p) and p:GetNWBool("agp_ls_on", false) and PowerGrid.SuitTiers[p:GetNWString("agp_suit_tier", "normal")]
	return t or PowerGrid.SuitTiers.normal
end
-- (walking and running speed: agp_ls_env.lua scales the player's walk / run speed; a SetupMove hook can only slow down -
-- the engine sets the top speed from the walk speed after it, so a light suit was not faster)
