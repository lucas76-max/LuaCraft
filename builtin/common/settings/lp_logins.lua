-- LuaCraft
-- Saved server logins (player name and password).
-- The data is kept in the encrypted Android vault (see core.lp_vault_*),
-- never in the normal settings file. Nothing is saved here unless the
-- native menu calls save() after the user enabled "Remember password".

local M = {}

local INDEX_KEY = "lp_pw_index"
local ENTRY_PREFIX = "lp_pw:"

local function vault_available()
	return core.lp_vault_get ~= nil and core.lp_vault_set ~= nil and
		core.lp_vault_delete ~= nil
end

local function entry_key(address, port)
	local addr = tostring(address or ""):trim():lower()
	local p = tonumber(port) or 30000
	return addr .. ":" .. tostring(p)
end

local function read_index()
	local raw = core.lp_vault_get(INDEX_KEY)
	if not raw or raw == "" then
		return {}
	end
	local ok, list = pcall(core.parse_json, raw)
	if not ok or type(list) ~= "table" then
		return {}
	end
	local out = {}
	for _, k in ipairs(list) do
		if type(k) == "string" then
			out[#out + 1] = k
		end
	end
	return out
end

local function write_index(list)
	if not vault_available() then
		return false
	end
	local ok, json = pcall(core.write_json, list, true)
	if not ok or type(json) ~= "string" then
		return false
	end
	return core.lp_vault_set(INDEX_KEY, json)
end

function M.available()
	return vault_available()
end

function M.get(address, port)
	if not vault_available() or not address or tostring(address) == "" then
		return nil
	end
	local raw = core.lp_vault_get(ENTRY_PREFIX .. entry_key(address, port))
	if not raw or raw == "" then
		return nil
	end
	local ok, entry = pcall(core.parse_json, raw)
	if ok and type(entry) == "table" then
		return entry
	end
	return nil
end

function M.save(address, port, name, password)
	if not vault_available() then
		return false
	end
	address = tostring(address or ""):trim()
	port = tonumber(port) or 30000
	if address == "" then
		return false
	end
	name = tostring(name or ""):trim()
	password = tostring(password or "")
	local id = entry_key(address, port)
	local list = read_index()

	if name == "" and password == "" then
		-- Nothing to remember for this server: forget it.
		core.lp_vault_delete(ENTRY_PREFIX .. id)
		for i = #list, 1, -1 do
			if list[i] == id then
				table.remove(list, i)
			end
		end
		write_index(list)
		return true
	end

	local entry = {
		address = address,
		port = port,
		name = name,
		password = password,
	}
	local ok, json = pcall(core.write_json, entry, true)
	if not ok or type(json) ~= "string" then
		return false
	end
	if not core.lp_vault_set(ENTRY_PREFIX .. id, json) then
		return false
	end
	local found = false
	for _, k in ipairs(list) do
		if k == id then
			found = true
			break
		end
	end
	if not found then
		list[#list + 1] = id
		write_index(list)
	end
	return true
end

function M.remove(address, port)
	if not vault_available() or not address then
		return false
	end
	local id = entry_key(address, port)
	core.lp_vault_delete(ENTRY_PREFIX .. id)
	local list = read_index()
	local changed = false
	for i = #list, 1, -1 do
		if list[i] == id then
			table.remove(list, i)
			changed = true
		end
	end
	if changed then
		write_index(list)
	end
	return true
end

local function collect(include_password)
	local out = {}
	if not vault_available() then
		return out
	end
	local list = read_index()
	local keep = {}
	local changed = false
	for _, id in ipairs(list) do
		local raw = core.lp_vault_get(ENTRY_PREFIX .. id)
		local ok, entry = false, nil
		if raw and raw ~= "" then
			ok, entry = pcall(core.parse_json, raw)
		end
		if ok and type(entry) == "table" then
			local item = {
				address = tostring(entry.address or ""),
				port = tonumber(entry.port) or 30000,
				name = tostring(entry.name or ""),
			}
			if include_password then
				item.password = tostring(entry.password or "")
			end
			out[#out + 1] = item
			keep[#keep + 1] = id
		else
			changed = true
		end
	end
	if changed then
		write_index(keep)
	end
	return out
end

-- List without passwords, for the settings page.
function M.list()
	return collect(false)
end

-- List with passwords, for auto-fill in the multiplayer menu only.
function M.list_full()
	return collect(true)
end

return M
