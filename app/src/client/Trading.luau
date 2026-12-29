--!strict
-- Keeps the trading window, the trade table and the result board in step with TradeService. Closing any of them, however
-- it happens, tells the server.

local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Remotes)
local Sounds = require(script.Parent.Sounds)
local Market = require(script.Parent.Screens.Market)
local TradeTable = require(script.Parent.Screens.TradeTable)

export type Host = {
	overlay: () -> Instance, -- closes whatever is open and gives the layer for the next window
	opened: (Frame) -> (), -- the window the Escape key and the lobby should know about
	close: () -> (),
	hide: () -> (), -- the lobby, until the next close
	free: () -> boolean, -- in the lobby, with nothing else open
	lobby: () -> boolean,
	owned: () -> { string },
	requests: () -> boolean,
	switchRequests: () -> (),
	waiting: (number) -> (),
	notice: (string) -> (),
}

local Trading = {}

function Trading.new(host: Host)
	local kind: string? = nil -- "market", "table" or "done"
	local window: Frame? = nil
	local update: ((any) -> ())? = nil
	local setting: (() -> ())? = nil
	local tick: (() -> ())? = nil
	local moving = false -- going from one of these windows to the next, so the server is not told it closed
	local asks = 0

	local function send(action: string, value: any?)
		Remotes.Trade:FireServer(action, value)
	end
	local function show(name: string, build: (Instance) -> Frame)
		moving = true
		local layer = host.overlay()
		moving = false
		update, setting, tick = nil, nil, nil
		local made = build(layer)
		kind, window = name, made
		host.opened(made)
		made.Destroying:Once(function()
			if window ~= made then
				return
			end
			kind, window, update, setting, tick = nil, nil, nil, nil, nil
			if not moving then
				if name == "table" then
					send("leave")
				end
				send("close")
			end
		end)
	end

	local function open()
		show("market", function(layer)
			local shade, refresh, repaint = Market.open(
				layer,
				host.requests,
				host.switchRequests,
				function(action, id)
					send(action, id)
				end,
				host.close
			)
			update, setting = refresh, repaint
			return shade
		end)
		send("open")
	end

	local connection = Remotes.Trade.OnClientEvent:Connect(function(action: string, value: any)
		if action == "asks" then
			if value > asks and kind == nil and host.free() then
				host.notice("Someone wants to trade with you. Open the 3 dots.")
			end
			asks = value
			host.waiting(value)
		elseif action == "market" then
			if kind == "market" and update then
				update(value)
			end
		elseif action == "table" then
			if not value then
				if kind == "table" then
					kind = nil -- the server closed it
					window = nil
					open()
				end
			elseif not host.lobby() then
				send("leave")
			elseif kind == "table" and update then
				update(value)
			else
				show("table", function(layer)
					local shade, refresh, step = TradeTable.open(layer, host.owned(), send, value)
					update, tick = refresh, step
					return shade
				end)
				host.hide()
			end
		elseif action == "closed" then
			host.notice(value)
			Sounds.play("trade_closed")
		elseif action == "done" and host.lobby() then
			kind, window = nil, nil
			Sounds.play("trade_done")
			show("done", function(layer)
				return Market.done(layer, value, host.close)
			end)
		end
	end)

	return {
		open = open,
		-- A setting changed.
		refresh = function()
			if setting and window and window.Parent then
				setting()
			end
		end,
		step = function()
			if tick and window and window.Parent then
				tick()
			end
		end,
		destroy = function()
			connection:Disconnect()
		end,
	}
end

return Trading
