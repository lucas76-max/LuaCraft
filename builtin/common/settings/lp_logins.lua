-- LuaCraft
-- Saved server logins (player names and passwords), several accounts per
-- server. The data is kept in the encrypted Android vault
-- (see core.lp_vault_*), never in the normal settings file. Nothing is saved
-- here unless the native menu calls save() after the user enabled
-- "Remember password".
--
-- Stored entry per server (key "lp_pw:<addr>:<port>"):
--   {"address":"...","port":30000,"last":"<name>",
--    "accounts":[{"name":"...","password":"..."}, ...]}
-- The old single-account format {address, port, name, password} is migrated
-- in memory when it is read.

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

-- Reads and normalizes the stored entry of one server.
-- Returns a table {address, port, last, accounts = { {name, password}, ... }}
-- or nil when the server has no saved account.
local function read_entry(address, port)
	if not vault_available() or not address or tostring(address) == "" then
		return nil
	end
	local raw = core.lp_vault_get(ENTRY_PREFIX .. entry_key(address, port))
	if not raw or raw == "" then
		return nil
	end
	local ok, entry = pcall(core.parse_json, raw)
	if not ok or type(entry) ~= "table" then
		return nil
	end

	local accounts = {}
	if type(entry.accounts) == "table" then
		for _, acc in ipairs(entry.accounts) do
			if type(acc) == "table" then
				accounts[#accounts + 1] = {
					name = tostring(acc.name or ""),
					password = tostring(acc.password or ""),
				}
			end
		end
	elseif entry.name ~= nil or entry.password ~= nil then
		-- Old format: one account per server.
		accounts[1] = {
			name = tostring(entry.name or ""),
			password = tostring(entry.password or ""),
		}
	end
	if #accounts == 0 then
		return nil
	end

	local out = {
		address = tostring(entry.address or address),
		port = tonumber(entry.port) or tonumber(port) or 30000,
		last = tostring(entry.last or entry.name or accounts[1].name or ""),
		accounts = accounts,
	}
	return out
end

-- Writes an entry and keeps the server in the index.
local function write_entry(address, port, entry)
	if not vault_available() then
		return false
	end
	local id = entry_key(address, port)
	local ok, json = pcall(core.write_json, entry, true)
	if not ok or type(json) ~= "string" then
		return false
	end
	if not core.lp_vault_set(ENTRY_PREFIX .. id, json) then
		return false
	end
	local list = read_index()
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

local function delete_entry(address, port)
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

local function find_last(accounts, last_name)
	for i, acc in ipairs(accounts) do
		if acc.name == last_name then
			return i
		end
	end
	return 1
end

function M.available()
	return vault_available()
end

-- Returns one account: the one matching `name` when given, otherwise the
-- last used account (or the first one).
function M.get(address, port, name)
	local entry = read_entry(address, port)
	if not entry then
		return nil
	end
	local acc = nil
	if name ~= nil then
		name = tostring(name)
		for _, a in ipairs(entry.accounts) do
			if a.name == name then
				acc = a
				break
			end
		end
	else
		acc = entry.accounts[find_last(entry.accounts, entry.last)]
	end
	if not acc then
		return nil
	end
	return {
		address = entry.address,
		port = entry.port,
		name = acc.name,
		password = acc.password,
	}
end

-- Returns all accounts (with passwords) of one server.
function M.accounts(address, port)
	local entry = read_entry(address, port)
	local out = {}
	if not entry then
		return out
	end
	for _, acc in ipairs(entry.accounts) do
		out[#out + 1] = { name = acc.name, password = acc.password }
	end
	return out
end

-- Adds or updates one account of a server and marks it as last used.
-- When both name and password are empty, the whole server entry is removed.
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

	if name == "" and password == "" then
		return delete_entry(address, port)
	end

	local entry = read_entry(address, port)
	if not entry then
		entry = {
			address = address,
			port = port,
			last = name,
			accounts = {},
		}
	else
		entry.address = address
		entry.port = port
	end

	local found = false
	for _, acc in ipairs(entry.accounts) do
		if acc.name == name then
			acc.password = password
			found = true
			break
		end
	end
	if not found then
		entry.accounts[#entry.accounts + 1] = { name = name, password = password }
	end
	entry.last = name
	return write_entry(address, port, entry)
end

-- Removes one account when `name` is given (the server entry is removed when
-- it was the last account). Without `name`, removes every account of the
-- server.
function M.remove(address, port, name)
	if not vault_available() or not address or tostring(address) == "" then
		return false
	end
	if name == nil then
		return delete_entry(address, port)
	end
	local entry = read_entry(address, port)
	if not entry then
		return false
	end
	name = tostring(name)
	local remaining = {}
	for _, acc in ipairs(entry.accounts) do
		if acc.name ~= name then
			remaining[#remaining + 1] = acc
		end
	end
	if #remaining == 0 then
		return delete_entry(address, port)
	end
	entry.accounts = remaining
	if entry.last == name then
		entry.last = remaining[1].name
	end
	return write_entry(address, port, entry)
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
			local address = tostring(entry.address or "")
			local port = tonumber(entry.port) or 30000
			local accounts = {}
			if type(entry.accounts) == "table" then
				for _, acc in ipairs(entry.accounts) do
					if type(acc) == "table" then
						accounts[#accounts + 1] = {
							name = tostring(acc.name or ""),
							password = tostring(acc.password or ""),
						}
					end
				end
			elseif entry.name ~= nil or entry.password ~= nil then
				accounts[1] = {
					name = tostring(entry.name or ""),
					password = tostring(entry.password or ""),
				}
			end
			if address ~= "" and #accounts > 0 then
				if include_password then
					local last_idx = find_last(accounts, tostring(entry.last or entry.name or accounts[1].name or ""))
					local full_accounts = {}
					for _, acc in ipairs(accounts) do
						full_accounts[#full_accounts + 1] = {
							name = acc.name,
							password = acc.password,
						}
					end
					out[#out + 1] = {
						address = address,
						port = port,
						name = accounts[last_idx].name,
						password = accounts[last_idx].password,
						last = accounts[last_idx].name,
						accounts = full_accounts,
					}
				else
					for _, acc in ipairs(accounts) do
						out[#out + 1] = {
							address = address,
							port = port,
							name = acc.name,
						}
					end
				end
				keep[#keep + 1] = id
			else
				changed = true
			end
		else
			changed = true
		end
	end
	if changed then
		write_index(keep)
	end
	return out
end

-- List without passwords, one entry per account, for the settings page.
function M.list()
	return collect(false)
end

-- List with passwords, one entry per server with an `accounts` array, for
-- auto-fill in the multiplayer menu only.
function M.list_full()
	return collect(true)
end

return M
