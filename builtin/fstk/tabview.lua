-- Luanti
-- Copyright (C) 2014 sapier
-- SPDX-License-Identifier: LGPL-2.1-or-later


--------------------------------------------------------------------------------
-- A tabview implementation                                                   --
-- Usage:                                                                     --
-- tabview.create: returns initialized tabview raw element                    --
-- element.add(tab): add a tab declaration                                    --
-- element.handle_buttons()                                                   --
-- element.handle_events()                                                    --
-- element.getFormspec() returns formspec of tabview                          --
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
local function add_tab(self,tab)
	assert(tab.size == nil or (type(tab.size) == table and
			tab.size.x ~= nil and tab.size.y ~= nil))
	assert(tab.cbf_formspec ~= nil and type(tab.cbf_formspec) == "function")
	assert(tab.cbf_button_handler == nil or
			type(tab.cbf_button_handler) == "function")
	assert(tab.cbf_events == nil or type(tab.cbf_events) == "function")

	local newtab = {
		name = tab.name,
		caption = tab.caption,
		button_handler = tab.cbf_button_handler,
		event_handler = tab.cbf_events,
		get_formspec = tab.cbf_formspec,
		tabsize = tab.tabsize,
		formspec_version = tab.formspec_version or 6,
		on_change = tab.on_change,
		tabdata = {},
	}

	self.tablist[#self.tablist + 1] = newtab

	if self.last_tab_index == #self.tablist then
		self.current_tab = tab.name
		if tab.on_activate ~= nil then
			tab.on_activate(nil,tab.name)
		end
	end
end

--------------------------------------------------------------------------------
-- LuaCraft: vertical sidebar layout -----------------------------------------
local function get_tab_caption(self, tab)
	local caption = tab.caption
	if type(caption) == "function" then
		caption = caption(self)
	end
	return caption
end

local function get_sidebar_formspec(self, tab, content)
	local lp = lp_theme
	local C = lp.C
	local bg = lp.bg_entry()
	local out = {
		string.format("formspec_version[6]size[%.2f,%.2f,false]anchor[0.5,0.5]",
			lp.W, lp.H),
		"bgcolor[" .. C.bg .. ";true]",
		lp.global_styles(),
		-- Full-bleed background screenshot (grayscale) with a dark veil.
		"image[0,0;" .. lp.n(lp.W) .. "," .. lp.n(lp.H) .. ";" ..
			lp.esc(defaulttexturedir .. bg.file) .. "]",
		"box[0,0;" .. lp.n(lp.W) .. "," .. lp.n(lp.H) .. ";#050505A6]",
		-- Extra shade behind the section titles, no frame or box.
		"box[0,0;" .. lp.n(lp.SIDEBAR_W) .. "," .. lp.n(lp.H) .. ";#05050559]",
		-- Brand
		"image[0.36,0.46;0.74,0.74;" .. lp.tex("lp_logo.png") .. "]",
		lp.label(1.22, 0.42, "LuaCraft",
			{ size = "*1.7", bold = true, color = C.title }),
		lp.label(1.24, 1.0, "ANDROID CLIENT",
			{ size = "*0.56", bold = true, color = "#B0B0B0" }),
	}

	-- Independent section titles, pushed to the left edge.
	for i, t in ipairs(self.tablist) do
		local y = lp.TITLE_Y + (i - 1) * lp.TITLE_STEP
		local active = (i == self.last_tab_index)
		local btn_name = self.name .. "_nav_" .. t.name
		local caption = get_tab_caption(self, t)
		local tw = math.min(4.1, #caption * 0.185 * lp.TITLE_FS + 0.28)
		if active then
			out[#out + 1] = "box[" .. lp.rect(lp.TITLE_X - 0.02, y + 0.14, 0.055, 0.52) ..
				";" .. C.accent .. "]"
		end
		out[#out + 1] = lp.btn_style(btn_name, active and "title_active" or "title",
			";font_size=*" .. lp.TITLE_FS)
		out[#out + 1] = string.format("button[%s;%s;%s]",
			lp.rect(lp.TITLE_X + 0.14, y, tw, 0.8), btn_name, lp.esc(caption))
	end

	-- Settings button and version footer
	if self.end_button then
		local eb = self.end_button
		out[#out + 1] = lp.btn_style(eb.name, "ghost")
		out[#out + 1] = "tooltip[" .. eb.name .. ";" .. lp.esc(eb.label) .. "]"
		out[#out + 1] = string.format("button[%s;%s;%s]",
			lp.rect(lp.TITLE_X + 0.1, 8.78, 2.3, 0.66), eb.name, lp.esc(eb.label))
	end
	local version = core.get_version()
	out[#out + 1] = lp.label(lp.TITLE_X + 0.12, 9.66,
		"LuaCraft 0.1  -  Luanti " .. (version.string or ""),
		{ size = "*0.62", color = "#8A8A8A" })
	out[#out + 1] = lp.label(lp.TITLE_X + 0.12, 10.0, "Background: " .. bg.title,
		{ size = "*0.56", color = "#6E6E6E" })

	-- Content area (flat, no outer card)
	out[#out + 1] = "container[" .. lp.n(lp.CONTENT_X) .. "," .. lp.n(lp.CONTENT_Y) .. "]"
	out[#out + 1] = content
	out[#out + 1] = "container_end[]"
	-- Fade overlay drawn on top while switching sections.
	out[#out + 1] = lp.fade_overlay()

	return table.concat(out)
end

--------------------------------------------------------------------------------
local function get_formspec(self)
	if self.hidden or (self.parent ~= nil and self.parent.hidden) then
		return ""
	end
	local tab = self.tablist[self.last_tab_index]

	local content, prepend = tab.get_formspec(self, tab.name, tab.tabdata, tab.tabsize)

	if self.sidebar then
		return get_sidebar_formspec(self, tab, content or "")
	end

	local TOUCH_GUI = core.settings:get_bool("touch_gui")

	local orig_tsize = tab.tabsize or { width = self.width, height = self.height }
	local tsize = { width = orig_tsize.width, height = orig_tsize.height }
	tsize.height = tsize.height
		+ TABHEADER_H -- tabheader included in formspec size
		+ (TOUCH_GUI and GAMEBAR_OFFSET_TOUCH or GAMEBAR_OFFSET_DESKTOP)
		+ GAMEBAR_H -- gamebar included in formspec size

	if self.parent == nil and not prepend then
		prepend = string.format("size[%f,%f,%s]", tsize.width, tsize.height,
				dump(self.fixed_size))

		local anchor_pos = TABHEADER_H + orig_tsize.height / 2
		prepend = prepend .. ("anchor[0.5,%f]"):format(anchor_pos / tsize.height)

		if tab.formspec_version then
			prepend = ("formspec_version[%d]"):format(tab.formspec_version) .. prepend
		end
	end

	local end_button_size = 0.75

	local tab_header_size = { width = tsize.width, height = TABHEADER_H }
	if self.end_button then
		tab_header_size.width = tab_header_size.width - end_button_size - 0.1
	end

	local formspec = (prepend or "")
	formspec = formspec .. ("bgcolor[;neither]container[0,%f]box[0,0;%f,%f;#0000008C]"):format(
			TABHEADER_H, orig_tsize.width, orig_tsize.height)
	formspec = formspec .. self:tab_header(tab_header_size) .. content

	if self.end_button then
		formspec = formspec ..
				("style[%s;noclip=true;border=false]"):format(self.end_button.name) ..
				("tooltip[%s;%s]"):format(self.end_button.name, self.end_button.label) ..
				("image_button[%f,%f;%f,%f;%s;%s;]"):format(
						self.width - end_button_size,
						(-tab_header_size.height - end_button_size) / 2,
						end_button_size,
						end_button_size,
						core.formspec_escape(self.end_button.icon),
						self.end_button.name)
	end

	formspec = formspec .. "container_end[]"

	return formspec
end

--------------------------------------------------------------------------------
local switch_to_tab
local function handle_nav_buttons(self, fields)
	for i, t in ipairs(self.tablist) do
		if fields[self.name .. "_nav_" .. t.name] then
			if i ~= self.last_tab_index then
				switch_to_tab(self, i)
			end
			return true
		end
	end
	return false
end

local function handle_buttons(self,fields)

	if self.hidden then
		return false
	end

	if self.sidebar and handle_nav_buttons(self, fields) then
		return true
	end

	if self:handle_tab_buttons(fields) then
		return true
	end

	if self.end_button and fields[self.end_button.name] then
		return self.end_button.on_click(self)
	end

	if self.glb_btn_handler ~= nil and
		self.glb_btn_handler(self, fields) then
		return true
	end

	local tab = self.tablist[self.last_tab_index]
	if tab.button_handler ~= nil then
		return tab.button_handler(self, fields, tab.name, tab.tabdata)
	end

	return false
end

--------------------------------------------------------------------------------
local function handle_events(self,event)

	if self.hidden then
		return false
	end

	if self.glb_evt_handler ~= nil and
		self.glb_evt_handler(self,event) then
		return true
	end

	local tab = self.tablist[self.last_tab_index]
	if tab.evt_handler ~= nil then
		return tab.evt_handler(self, event, tab.name, tab.tabdata)
	end

	return false
end


--------------------------------------------------------------------------------
local function tab_header(self, size)
	local toadd = ""

	for i = 1, #self.tablist do
		if toadd ~= "" then
			toadd = toadd .. ","
		end

		local caption = self.tablist[i].caption
		if type(caption) == "function" then
			caption = caption(self)
		end

		toadd = toadd .. caption
	end
	return string.format("tabheader[%f,%f;%f,%f;%s;%s;%i;true;false]",
			self.header_x, self.header_y, size.width, size.height, self.name, toadd, self.last_tab_index)
end

--------------------------------------------------------------------------------
switch_to_tab = function(self, index)
	--first call on_change for tab to leave
	if self.tablist[self.last_tab_index].on_change ~= nil then
		self.tablist[self.last_tab_index].on_change("LEAVE",
				self.current_tab, self.tablist[index].name)
	end

	--update tabview data
	self.last_tab_index = index
	local old_tab = self.current_tab
	self.current_tab = self.tablist[index].name

	if (self.autosave_tab) then
		core.settings:set(self.name .. "_LAST",self.current_tab)
	end

	-- call for tab to enter
	if self.tablist[index].on_change ~= nil then
		self.tablist[index].on_change("ENTER",
				old_tab,self.current_tab)
	end

	if self.sidebar and lp_theme.trigger_fade then
		lp_theme.trigger_fade()
	end
end

--------------------------------------------------------------------------------
local function handle_tab_buttons(self,fields)
	--save tab selection to config file
	if fields[self.name] then
		local index = tonumber(fields[self.name])
		switch_to_tab(self, index)
		return true
	end

	return false
end

--------------------------------------------------------------------------------
local function set_tab_by_name(self, name)
	for i=1,#self.tablist,1 do
		if self.tablist[i].name == name then
			switch_to_tab(self, i)
			return true
		end
	end

	return false
end

--------------------------------------------------------------------------------
local function hide_tabview(self)
	self.hidden=true

	--call on_change as we're not gonna show self tab any longer
	if self.tablist[self.last_tab_index].on_change ~= nil then
		self.tablist[self.last_tab_index].on_change("LEAVE",
				self.current_tab, nil)
	end
end

--------------------------------------------------------------------------------
local function show_tabview(self)
	self.hidden=false

	-- call for tab to enter
	if self.tablist[self.last_tab_index].on_change ~= nil then
		self.tablist[self.last_tab_index].on_change("ENTER",
				nil,self.current_tab)
	end
end

local tabview_metatable = {
	add                       = add_tab,
	handle_buttons            = handle_buttons,
	handle_events             = handle_events,
	get_formspec              = get_formspec,
	show                      = show_tabview,
	hide                      = hide_tabview,
	delete                    = function(self) ui.delete(self) end,
	set_parent                = function(self,parent) self.parent = parent end,
	set_autosave_tab          =
			function(self,value) self.autosave_tab = value end,
	set_tab                   = set_tab_by_name,
	set_global_button_handler =
			function(self,handler) self.glb_btn_handler = handler end,
	set_global_event_handler =
			function(self,handler) self.glb_evt_handler = handler end,
	set_fixed_size =
			function(self,state) self.fixed_size = state end,
	set_end_button =
			function(self, v) self.end_button = v end,
	set_sidebar =
			function(self, value) self.sidebar = value end,
	tab_header = tab_header,
	handle_tab_buttons = handle_tab_buttons
}

tabview_metatable.__index = tabview_metatable

--------------------------------------------------------------------------------
function tabview_create(name, size, tabheaderpos)
	local self = {}

	self.name     = name
	self.type     = "toplevel"
	self.width    = size.x
	self.height   = size.y
	self.header_x = tabheaderpos.x
	self.header_y = tabheaderpos.y

	setmetatable(self, tabview_metatable)

	self.fixed_size     = true
	self.hidden         = true
	self.current_tab    = nil
	self.last_tab_index = 1
	self.tablist        = {}

	self.autosave_tab   = false
	self.sidebar        = false

	ui.add(self)
	return self
end
