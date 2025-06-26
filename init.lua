local WindowFilter = hs.window.filter

local TileMac = {}

TileMac.__index = TileMac

TileMac.name = "TileMac"
TileMac.version = "0.1"
TileMac.author = "razvanalex"
TileMac.homepage = "https://github.com/razvanalex/TileMac.spoon"
TileMac.license = "MIT - https://opensource.org/licenses/MIT"

TileMac.enabled = true

TileMac.config = {
	margin = 8,
}

-- TileMac.logger = hs.logger.new(TileMac.name)
hs.logger.defaultLogLevel = 'debug'
TileMac.logger = hs.logger.new(TileMac.name, 'debug')

local cacheDir = os.getenv("HOME") .. "/.cache/TileMac"
local cacheFile = cacheDir .. "/precomputed.json"

local function ensureCacheDir()
    hs.fs.mkdir(cacheDir)
end

local function loadCache()
    local file = io.open(cacheFile, "r")
    if file then
        local data = file:read("*a")
        file:close()
        local ok, tbl = pcall(hs.json.decode, data)
        if ok and type(tbl) == "table" then
            TileMac.cache = tbl
            return
        end
    end
    TileMac.cache = { metadata = { version = TileMac.version }, applications = {} }
end

local function saveCache()
    ensureCacheDir()
    local file = io.open(cacheFile, "w")
    if file then
        file:write(hs.json.encode(TileMac.cache))
        file:close()
    end
end

local function updateCacheForWin(win)
    local screenFrame = win:screen():frame()
    local resKey = screenFrame.w .. "x" .. screenFrame.h
    local f = win:frame()
    local id = win:id()
    local appName = win:application():name()
    local title = win:title()

    TileMac.cache.applications[resKey] = TileMac.cache.applications[resKey] or {}
    local entries = TileMac.cache.applications[resKey]

    for _, e in ipairs(entries) do
        if e.app == appName and e.title == title then
            e.id = id
            e.w, e.h, e.x, e.y = f.w, f.h, f.x, f.y
            saveCache()
            return
        end
    end

    local entry = {
        id = id,
        app = appName,
        title = title,
        w = f.w,
        h = f.h,
        x = f.x,
        y = f.y,
    }
    table.insert(entries, entry)
    saveCache()
end

local function isResizable(win)
	local canResize = win:isMaximizable()
	return canResize
end

local function maximizeWindow(win)
	local screen = win:screen()
	local frame = screen:frame()
	local margin = TileMac.config.margin

	if isResizable(win) then
		TileMac.logger.d("Window is resizable, setting frame")

		local expectedW = frame.w - (2 * margin)
		local expectedH = frame.h - (2 * margin)

		win:setFrame({
			x = frame.x + margin,
			y = frame.y + margin,
			w = expectedW,
			h = expectedH,
		})
		updateCacheForWin(win)

		hs.timer.doAfter(2 * hs.window.animationDuration, function()
			TileMac.logger.d("Checking if window is resized correctly")

			local size = win:size()
			local centeredW = frame.x + (frame.w - size.w) / 2
			local centeredH = frame.y + (frame.h - size.h) / 2

			if size.w < expectedW or size.h < expectedH then
				local frameInfo = "Frame {x: "
					.. frame.x
					.. " y: "
					.. frame.y
					.. " w: "
					.. frame.w
					.. " h: "
					.. frame.h
					.. "}"
				local windowInfo = "Window {w: " .. size.w .. " h: " .. size.h .. "}"
				local posInfo = "New Position {x: " .. centeredW .. " y: " .. centeredH .. "}"
				TileMac.logger.d("Need to resize again:", frameInfo, " ", windowInfo, " ", posInfo)

				win:setFrame({
					x = centeredW,
					y = centeredH,
					w = size.w,
					h = size.h,
				})
				updateCacheForWin(win)
			end
		end)
	else
		TileMac.logger.d("Window is not resizable, centering instead")
		win:centerOnScreen()
		updateCacheForWin(win)
	end
end

local function maximizeWindowCached(win)
    local screenFrame = win:screen():frame()
    local resKey = screenFrame.w .. "x" .. screenFrame.h
    local entries = TileMac.cache.applications[resKey] or {}
    local appName = win:application():name()
    local title = win:title()

    for i = #entries, 1, -1 do
        local e = entries[i]
        if e.app == appName and e.title == title then
            TileMac.logger.d("Applying cached window frame for", appName, title)
            win:setFrame({ x = e.x, y = e.y, w = e.w, h = e.h })
            return
        end
    end

    TileMac.logger.d("No cached frame found, using default maximize for", appName, title)

    maximizeWindow(win)
end

local function maximizeAppWindows(app)
	local allWindows = TileMac.window_filter:getWindows()

	if #allWindows == 0 then
		-- TODO: Maybe find a way to avoid recursion
		hs.timer.doAfter(hs.window.animationDuration, function()
			maximizeAppWindows(app)
		end)
		return
	end

	TileMac.logger.d("Maximizing window:", #allWindows, " ", app:name())

	for _, win in ipairs(allWindows) do
		if win:isStandard() then
			TileMac.logger.d("Maximize standard window:", win:title())
			maximizeWindowCached(win)
		else
			TileMac.logger.d("Skipping non-standard window:", win:title())
		end
	end
end

function TileMac:IPC()
	require("hs.ipc")

	if hs.ipc then
        hs.ipc.cliInstall("/opt/homebrew")

		hs.ipc.serverCallback = function(command, args)
			if command == "tilemac" and args[1] then
				if args[1] == "enable" then
					TileMac:enable()
					return "TileMac enabled"
				elseif args[1] == "disable" then
					TileMac:disable()
					return "TileMac disabled"
				elseif args[1] == "toggle" then
					if TileMac.enabled then
						TileMac:disable()
						return "TileMac disabled"
					else
						TileMac:enable()
						return "TileMac enabled"
					end	
				elseif args[1] == "status" then
					return TileMac.enabled and "enabled" or "disabled"
				end
			end
			return nil
		end
	end

	hs.urlevent.bind("tilemac", function(eventName, params)
		local action = params.action
	
		if action == "enable" then
			TileMac:enable()
		elseif action == "disable" then
			TileMac:disable()
		elseif action == "toggle" then
			if TileMac.enabled then TileMac:disable() else TileMac:enable() end
		end
	end)
end

function TileMac:enable()
    TileMac.logger.i("Enabling TileMac")
    TileMac.enabled = true
end

function TileMac:disable()
    TileMac.logger.i("Disabling TileMac")
    TileMac.enabled = false
end

function TileMac:start()
	TileMac.logger.d("Starting TileMac Spoon")

	TileMac:IPC()
	loadCache()

	TileMac.window_filter = WindowFilter.new():setDefaultFilter()

	TileMac.window_filter:subscribe({
		WindowFilter.windowFocused,
		WindowFilter.windowVisible,
		WindowFilter.windowNotVisible,
		WindowFilter.windowFullscreened,
		WindowFilter.windowUnfullscreened,
		WindowFilter.windowDestroyed,
	}, function(window, _, event)
		if window and window:application() and TileMac.enabled then
			maximizeAppWindows(window:application())
		end
	end)

	return self
end

function TileMac:stop()
	TileMac.logger.d("Stopping TileMac Spoon")
end

-- Console helper for easy status/enable/disable
_G.tilemac = function(cmd)
    if hs.ipc and hs.ipc.serverCallback then
        local res = hs.ipc.serverCallback("tilemac", {cmd})
        return res
    end
    return nil
end

return TileMac
