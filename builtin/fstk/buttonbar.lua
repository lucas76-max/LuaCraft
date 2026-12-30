-- Luanti
-- Copyright (C) 2014 sapier
-- Copyright (C) 2023 Gregor Parzefall
-- SPDX-License-Identifier: LGPL-2.1-or-later

-- LuaCraft: monochrome text tiles instead of coloured game icons.
local BASE_SPACING = 0.12
local TILE_WIDTH = 2.05

local function buttonbar_formspec(self)
	if self.hidden then
		return ""
	end

	local lp = lp_theme
	local out = {
		-- top separator
		string.format("box[%f,%f;%f,0.014;#1E1E1E]", self.pos.x, self.pos.y, self.size.x),
	}

	local btn_h = self.size.y - 0.24
	local btn_w = TILE_WIDTH
	local n = #self.buttons
	local scroll_w = 0.5

	local function calc_per_page(reserve_scroll)
		local usable = self.size.x - BASE_SPACING
		if reserve_scroll then
			usable = usable - 2 * (scroll_w + BASE_SPACING)
		end
		return math.max(1, math.floor(usable / (btn_w + BASE_SPACING)))
	end

	local per_page = calc_per_page(false)
	if n > per_page then
		per_page = calc_per_page(true)
	end

	self.num_pages = math.max(1, math.ceil(n / per_page))
	self.cur_page = math.min(self.cur_page or 1, self.num_pages)
	local first_btn = (self.cur_page - 1) * per_page + 1
	local show_scroll = self.num_pages > 1

	local x = self.pos.x + BASE_SPACING
	local y = self.pos.y + 0.12

	if show_scroll then
		out[#out + 1] = lp.btn_style(self.btn_prev_name, "ghost", ";font_size=*0.95")
		out[#out + 1] = string.format("button[%f,%f;%f,%f;%s;<]",
			x, y, scroll_w, btn_h, self.btn_prev_name)
		x = x + scroll_w + BASE_SPACING
	end

	for i = first_btn, first_btn + per_page - 1 do
		local btn = self.buttons[i]
		if btn == nil then
			break
		end
		out[#out + 1] = lp.btn_style(btn.name, "ghost", ";font_size=*0.88")
		if btn.tooltip ~= "" then
			out[#out + 1] = "tooltip[" .. btn.name .. ";" ..
				core.formspec_escape(btn.tooltip) .. "]"
		end
		out[#out + 1] = string.format("button[%f,%f;%f,%f;%s;%s]",
			x, y, btn_w, btn_h, btn.name, btn.caption)
		x = x + btn_w + BASE_SPACING
	end

	if show_scroll then
		local nx = self.pos.x + self.size.x - BASE_SPACING - scroll_w
		out[#out + 1] = lp.btn_style(self.btn_next_name, "ghost", ";font_size=*0.95")
		out[#out + 1] = string.format("button[%f,%f;%f,%f;%s;>]",
			nx, y, scroll_w, btn_h, self.btn_next_name)
	end

	return table.concat(out)
end

local function buttonbar_buttonhandler(self, fields)
	if fields[self.btn_prev_name] then
		if self.cur_page > 1 then
			self.cur_page = self.cur_page - 1
			return true
		elseif self.cur_page == 1 then
			self.cur_page = self.num_pages
			return true
		end
	end

	if fields[self.btn_next_name] then
		if self.cur_page < self.num_pages then
			self.cur_page = self.cur_page + 1
			return true
		elseif self.cur_page == self.num_pages then
			self.cur_page = 1
			return true
		end
	end

	for _, btn in ipairs(self.buttons) do
		if fields[btn.name] then
			return self.userbuttonhandler(fields)
		end
	end
end

local buttonbar_metatable = {
	handle_buttons = buttonbar_buttonhandler,
	handle_events  = function(self, event) end,
	get_formspec   = buttonbar_formspec,

	hide = function(self) self.hidden = true end,
	show = function(self) self.hidden = false end,

	delete = function(self) ui.delete(self) end,

	add_button = function(self, name, caption, image, tooltip)
		if caption == nil then caption = "" end
		if image == nil then image = "" end
		if tooltip == nil then tooltip = "" end

		table.insert(self.buttons, {
			name = name,
			caption = caption,
			image = image,
			tooltip = tooltip,
		})
	end,
}

buttonbar_metatable.__index = buttonbar_metatable

function buttonbar_create(name, pos, size, bgcolor, cbf_buttonhandler)
	assert(type(name)              == "string"  )
	assert(type(pos)               == "table"   )
	assert(type(size)              == "table"   )
	assert(type(bgcolor)           == "string"  )
	assert(type(cbf_buttonhandler) == "function")

	local self = {}
	self.type = "addon"
	self.name = name
	self.pos = pos
	self.size = size
	self.bgcolor = bgcolor
	self.userbuttonhandler = cbf_buttonhandler

	self.hidden = false
	self.buttons = {}
	self.num_pages = 1
	self.cur_page = 1

	self.btn_prev_name = "btnbar_prev_" .. self.name
	self.btn_next_name = "btnbar_next_" .. self.name

	setmetatable(self, buttonbar_metatable)

	ui.add(self)
	return self
end
