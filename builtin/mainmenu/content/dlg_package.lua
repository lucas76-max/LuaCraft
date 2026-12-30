-- Luanti
-- Copyright (C) 2018-24 rubenwardy
-- SPDX-License-Identifier: LGPL-2.1-or-later

local function strip_markup(text)
	if not text then
		return ""
	end
	text = text:gsub("<[^>]->", "")
	text = text:gsub("&lt;", "<"):gsub("&gt;", ">")
	text = text:gsub("&quot;", "\""):gsub("&#39;", "'"):gsub("&amp;", "&")
	return text
end

local function get_package_text(package, info, loading_error)
	local lines = {}
	lines[#lines + 1] = package.short_description or ""
	if info then
		lines[#lines + 1] = ""
		lines[#lines + 1] = strip_markup(info.long_description.head)
		lines[#lines + 1] = strip_markup(info.long_description.body)
	elseif loading_error then
		lines[#lines + 1] = ""
		lines[#lines + 1] = hgettext("Error loading package information")
	else
		lines[#lines + 1] = ""
		lines[#lines + 1] = hgettext("Loading...")
	end
	return table.concat(lines, "\n")
end

local lp = rawget(_G, "lp_theme")

local function get_formspec(data)
	local package = data.package
	local window_padding = contentdb.get_formspec_padding()
	local size = contentdb.get_formspec_size()
	size.x = math.min(size.x, 20)
	local W = size.x - window_padding.x * 2
	local H = size.y - window_padding.y * 2

	if not data.info then
		if not data.loading and not data.loading_error then
			data.loading = true

			contentdb.get_full_package_info(package, function(info)
				data.loading = false

				if info == nil then
					data.loading_error = true
					ui.update()
					return
				end

				assert(data.package.name == info.name)
				data.info = info
				-- note: get_full_package_info can also return cached info immediately
				ui.update()
			end)
		end
	end

	-- Check installation status
	contentdb.update_paths()

	local info = data.info

	local info_line
	if info then
		--[[ TRANSLATORS: Info line for a ContentDB package:
		$1 = author,
		$2 = number of downloads,
		$3, $4, $5 = number of positive/neutral/negative reviews ]]
		info_line = fgettext_ne("by $1  -  $2 downloads  -  +$3 / $4 / -$5",
			info.author, info.downloads,
			info.reviews.positive, info.reviews.neutral, info.reviews.negative)
	else
		info_line = fgettext_ne("by $1", package.author)
	end

	local bottom_buttons_y = H - 0.8

	local formspec = {
		"formspec_version[3]",
		"size[", size.x, ",", size.y, "]",
		lp and lp.dialog_body(size.x, size.y) or "bgcolor[#000000;true]",

		"container[", window_padding.x, ",", window_padding.y, "]",

		"button[0,", bottom_buttons_y, ";2,0.8;back;", fgettext("Back"), "]",
		"button[", (W - 3), ",", bottom_buttons_y, ";3,0.8;open_contentdb;",
			fgettext("ContentDB page"), "]",

		"label[0,0.4;", core.formspec_escape(package.title), "]",
		"label[0,1.2;", core.formspec_escape(info_line), "]",
	}

	table.insert_all(formspec, {
		"container[", W - 6, ",0]"
	})

	local left_button_rect = "0,0;2.875,1"
	local right_button_rect = "3.125,0;2.875,1"
	if package.downloading then
		formspec[#formspec + 1] = "button[3.5,0;2.5,1;downloading;...]"
	elseif package.queued then
		formspec[#formspec + 1] = "button[3.125,0;2.875,1;queued;" .. fgettext("Queued") .. "]"
	elseif not package.path then
		-- TRANSLATORS: $1 = download size
		local label = info and fgettext("Install [$1]", info.download_size) or
			fgettext("Install")
		formspec[#formspec + 1] = "button[" .. right_button_rect .. ";install;" .. label .. "]"
	else
		if package.installed_release < package.release then
			-- The install_ action also handles updating
			formspec[#formspec + 1] = "button[" .. left_button_rect .. ";install;" ..
				fgettext("Update") .. "]"
		end
		formspec[#formspec + 1] = "button[" .. right_button_rect .. ";uninstall;" ..
			fgettext("Uninstall") .. "]"
	end

	local current_tab = data.current_tab or 1
	local tab_titles = {
		fgettext("Description"),
	}
	if info then
		local review_count = info.reviews.positive + info.reviews.neutral + info.reviews.negative
		table.insert(tab_titles, fgettext("Information"))
		table.insert(tab_titles, fgettext("Reviews") .. core.formspec_escape(" [" .. review_count .. "]"))
	end

	local tab_body_height = bottom_buttons_y - 2.8

	table.insert_all(formspec, {
		"container_end[]",

		"tabheader[0,2.55;", W, ",0.8;tabs;",
		table.concat(tab_titles, ","), ";", current_tab, "]",

		"container[0,2.8]",
	})

	if current_tab == 1 then
		table.insert_all(formspec, {
			"textarea[0,0;", W, ",", tab_body_height - 0.375,
			";desc;;", core.formspec_escape(get_package_text(package, info, data.loading_error)), "]",
		})
	elseif current_tab == 2 then
		assert(info)
		local text = strip_markup(info.info_hypertext.head) .. "\n" ..
			strip_markup(info.info_hypertext.body)
		table.insert_all(formspec, {
			"textarea[0,0;", W, ",", tab_body_height - 0.375,
			";info;;", core.formspec_escape(text), "]",
		})
	elseif current_tab == 3 then
		assert(info)
		if not package.reviews and not data.reviews_error and not data.reviews_loading then
			data.reviews_loading = true

			contentdb.get_package_reviews(package, function(reviews)
				if not reviews then
					data.reviews_error = true
				end
				ui.update()
			end)
		end

		if package.reviews then
			local text = strip_markup(package.reviews.head) .. "\n" ..
				strip_markup(package.reviews.body)
			table.insert_all(formspec, {
				"textarea[0,0;", W, ",", tab_body_height - 0.375,
				";reviews;;", core.formspec_escape(text), "]",
			})
		elseif data.reviews_error then
			table.insert_all(formspec, {"label[2,2;", fgettext("Error loading reviews"), "]"} )
		else
			table.insert_all(formspec, {"label[2,2;", fgettext("Loading..."), "]"} )
		end
	else
		error("Unknown tab " .. current_tab)
	end

	formspec[#formspec + 1] = "container_end[]"
	formspec[#formspec + 1] = "container_end[]"

	return table.concat(formspec)
end


local function handle_submit(this, fields)
	local package = this.data.package

	if fields.back then
		this:delete()
		return true
	end

	if fields.open_contentdb then
		local version = core.get_version()
		local url = core.settings:get("contentdb_url") .. "/packages/" .. package.url_part ..
					"/?protocol_version=" .. core.urlencode(core.get_max_supp_proto()) ..
				"&engine_version=" .. core.urlencode(version.string)
		core.open_url(url)
		return true
	end

	if fields.install then
		install_or_update_package(this, package)
		return true
	end

	if fields.uninstall then
		local dlg = create_delete_content_dlg(package)
		dlg:set_parent(this)
		this:hide()
		dlg:show()
		return true
	end

	if fields.tabs then
		this.data.current_tab = tonumber(fields.tabs)
		return true
	end
end


local function handle_events(event)
	if event == "WindowInfoChange" then
		ui.update()
		return true
	end

	return false
end


function create_package_dialog(package)
	assert(package)

	local dlg = dialog_create("package_dialog_" .. package.id,
			get_formspec,
			handle_submit,
			handle_events)
	local data = dlg.data

	data.package = package
	data.info = nil
	data.loading = false
	data.loading_error = nil
	data.current_tab = 1
	return dlg
end
