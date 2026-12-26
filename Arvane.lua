-- ARVANE.client.lua • LocalScript di StarterPlayer > StarterPlayerScripts
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Tweens = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("ArvaneUI")
if oldGui then oldGui:Destroy() end

-- ===== _G CONFIG DEFAULTS (sinkron dengan im.lua & main.lua) =====
local CONFIG_FILE = "Arvane_FishingConfig.json"
local DEFAULTS = {
	AutoCast = false,
	AutoReel = false,
	InstantReel = false,
	AutoShake = false,
	AutoPerfectCatch = false,
	InstantCast = false,
	AutoSell = false,
	AutoBuyRod = false,
	perfectCastEnabled = 0,
	PerfectCatchChance = 100,
	barSize = 1,
	BreakStreakEnabled = false,
	BreakStreakCount = 10,
	ReelMode = "Instant",
}

if not _G.Config then _G.Config = {} end
for k, v in pairs(DEFAULTS) do
	if _G.Config[k] == nil then _G.Config[k] = v end
end
if not _G.__var then
	_G.__var = { AutoSnapEnabled = false, barSize = _G.Config.barSize or 1 }
end

local function saveConfig()
	pcall(function()
		if writefile then
			writefile(CONFIG_FILE, HttpService:JSONEncode(_G.Config))
		end
	end)
end

local function loadConfig()
	local ok = pcall(function()
		if isfile and readfile and isfile(CONFIG_FILE) then
			local decoded = HttpService:JSONDecode(readfile(CONFIG_FILE))
			if type(decoded) == "table" then
				for k, v in pairs(decoded) do
					if DEFAULTS[k] ~= nil then _G.Config[k] = v end
				end
			end
		end
	end)
	_G.__var.barSize = tonumber(_G.Config.barSize) or 1
	return ok
end

local function resetConfig()
	for k, v in pairs(DEFAULTS) do _G.Config[k] = v end
	_G.__var.barSize = 1
	saveConfig()
end

loadConfig()

-- ===== LOAD FISHING MODULES (once) =====
if not _G.__ArvaneFishingLoaded then
	_G.__ArvaneFishingLoaded = true

	-- AutoCast
	do
		local LocalPlayer = player
		local castRemote = nil
		local heartbeatConn = nil
		local S_CAST, S_WAIT, S_LOCK = 1, 2, 3
		local state = S_CAST
		local lastTick = 0
		local lastCastTick = 0
		local lockStartTick = 0
		local lockedCF = nil
		local bobberRef = nil
		local THROTTLE = 0.01

		local function GetTargetPosition(hrp)
			if not hrp then hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") end
			if not hrp then return nil end
			local hrpPos = hrp.Position
			local carrotSecretFolder = workspace:FindFirstChild("world")
				and workspace.world:FindFirstChild("map")
				and workspace.world.map:FindFirstChild("Carrot Secret")
			if carrotSecretFolder then
				local closestDist, closestMesh = math.huge, nil
				for _, model in ipairs(carrotSecretFolder:GetChildren()) do
					local mesh = model:FindFirstChild("Meshes/CarrotPool_Cube.001 (1)")
					if mesh and mesh:IsA("MeshPart") then
						local dist = (hrpPos - mesh.Position).Magnitude
						if dist < closestDist then closestDist, closestMesh = dist, mesh end
					end
				end
				if closestMesh and closestDist < 50 then
					return CFrame.new(closestMesh.Position - Vector3.new(0, 3, 0))
				end
			end
			local Params = RaycastParams.new()
			Params.FilterType = Enum.RaycastFilterType.Include
			Params.FilterDescendantsInstances = {workspace.Terrain}
			Params.IgnoreWater = false
			local scanY = hrpPos.Y + 50
			local lookVec = hrp.CFrame.LookVector
			for _, dist in ipairs({10, 15, 20, 25, 30, 35, 45}) do
				local testPos = hrpPos + (lookVec * dist)
				local res = workspace:Raycast(Vector3.new(testPos.X, scanY, testPos.Z), Vector3.new(0, -300, 0), Params)
				if res and res.Instance:IsA("Terrain") and res.Material == Enum.Material.Water then
					return CFrame.new(res.Position - Vector3.new(0, 3, 0))
				end
			end
			local bestPos, bestDist = nil, math.huge
			for i = 0, 23 do
				local angle = (i / 24) * (math.pi * 2)
				local cosA, sinA = math.cos(angle), math.sin(angle)
				for _, radius in ipairs({8, 12, 16, 22, 30, 40}) do
					local sx, sz = hrpPos.X + cosA * radius, hrpPos.Z + sinA * radius
					local res = workspace:Raycast(Vector3.new(sx, scanY, sz), Vector3.new(0, -300, 0), Params)
					if res and res.Instance:IsA("Terrain") and res.Material == Enum.Material.Water then
						if radius < bestDist then bestDist, bestPos = radius, res.Position end
						break
					end
				end
			end
			if bestPos then return CFrame.new(bestPos - Vector3.new(0, 3, 0)) end
			local head = hrp.Parent and hrp.Parent:FindFirstChild("Head")
			local basePos = head and head.Position or hrpPos
			return CFrame.new(basePos + (lookVec * 10) - Vector3.new(0, 11, 0))
		end

		local function InstantTeleportBobber(bobber, targetCF, hrp)
			if not bobber or not bobber.Parent then return targetCF end
			local humanoidRootPart = hrp or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart"))
			local finalCF = targetCF or GetTargetPosition(humanoidRootPart)
			if not finalCF then return targetCF end
			pcall(function() bobber:PivotTo(finalCF) end)
			return finalCF
		end
		_G.InstantTeleportBobber = InstantTeleportBobber
		_G.GetTargetPosition = GetTargetPosition

		local function getCastRemote()
			if castRemote and castRemote.Parent then return castRemote end
			pcall(function()
				local pkg = ReplicatedStorage:FindFirstChild("packages")
				local net = pkg and pkg:FindFirstChild("Net")
				if net then castRemote = net:FindFirstChild("RF/FishingRod/Cast") end
				if not castRemote then
					castRemote = ReplicatedStorage:WaitForChild("packages", 5)
						:WaitForChild("Net", 5)
						:WaitForChild("RF/FishingRod/Cast", 5)
				end
			end)
			return castRemote
		end

		local function getRod(char)
			if not char then return nil end
			local rodName = nil
			pcall(function() rodName = workspace.PlayerStats[LocalPlayer.Name].T[LocalPlayer.Name].Stats.rod.Value end)
			if rodName and rodName ~= "" then
				local rod = char:FindFirstChild(rodName)
				if rod then return rod end
			end
			for _, v in ipairs(char:GetChildren()) do
				if v:IsA("Tool") then return v end
			end
			return nil
		end

		local function resetState(bypassCooldown)
			state = S_CAST
			lockedCF = nil
			lockStartTick = 0
			if bypassCooldown then lastCastTick = 0 end
			bobberRef = nil
		end
		_G.ResetAutoCastState = resetState

		task.spawn(function()
			while true do
				task.wait(1)
				if not (_G.Config and _G.Config.AutoCast) or _G.IsReeling then continue end
				local now = tick()
				if state == S_LOCK and lockStartTick > 0 and (now - lockStartTick > 4) then
					pcall(function()
						local events = ReplicatedStorage:FindFirstChild("events")
						local dropRod = events and (events:FindFirstChild("drop_bobber") or events:FindFirstChild("DropBobber"))
						if dropRod then dropRod:FireServer() end
					end)
					resetState(true)
				end
			end
		end)

		local MIN_CAST_INTERVAL = 0.25
		local function doCast()
			local now = tick()
			if now - lastCastTick < MIN_CAST_INTERVAL then return end
			local remote = getCastRemote()
			if not remote then return end
			lastCastTick = now
			state = S_WAIT
			lockedCF = nil
			bobberRef = nil
			task.spawn(function()
				pcall(function()
					local power = (math.random(10) > 7) and math.random(95, 99) or 100
					local perfect = math.random(100) <= (type(_G.Config.perfectCastEnabled) == "number" and _G.Config.perfectCastEnabled or 0)
					remote:InvokeServer(power, perfect)
				end)
			end)
		end

		heartbeatConn = RunService.Heartbeat:Connect(function()
			local now = tick()
			if now - lastTick < THROTTLE then return end
			lastTick = now
			if not (_G.Config and _G.Config.AutoCast) then return end
			local char = LocalPlayer.Character
			if not char or _G.IsReeling then return end
			if char:GetAttribute("Reeling") then
				local pg = LocalPlayer:FindFirstChild("PlayerGui")
				local reelGui = pg and pg:FindFirstChild("reel")
				local shakeui = pg and pg:FindFirstChild("shakeui")
				if (reelGui and reelGui.Enabled) or (shakeui and shakeui.Enabled) then return end
				pcall(function() char:SetAttribute("Reeling", nil) end)
			end
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if not hrp then return end
			local rod = getRod(char)
			if not rod then resetState(); return end

			if state == S_CAST then
				doCast()
			elseif state == S_WAIT then
				local b = rod:FindFirstChild("bobber") or rod:FindFirstChild("Bobber")
				if b and b.Parent then
					if _G.Config.InstantCast then lockedCF = InstantTeleportBobber(b, nil, hrp) end
					bobberRef = b
					state = S_LOCK
					lockStartTick = tick()
				elseif now - lastCastTick > 0.85 then
					state = S_CAST
				end
			elseif state == S_LOCK then
				if _G.Config.InstantCast and lockedCF and bobberRef and bobberRef.Parent then
					pcall(function() bobberRef:PivotTo(lockedCF) end)
				end
				if lockStartTick > 0 and (now - lockStartTick > 4) then
					pcall(function()
						local events = ReplicatedStorage:FindFirstChild("events")
						local dropRod = events and (events:FindFirstChild("drop_bobber") or events:FindFirstChild("DropBobber"))
						if dropRod then dropRod:FireServer() end
					end)
					resetState()
					return
				end
				if not (bobberRef and bobberRef.Parent) then
					if _G.IsReeling or char:GetAttribute("Reeling") then return end
					if not _G._bobberGoneTick then _G._bobberGoneTick = now end
					if now - _G._bobberGoneTick < 0.15 then return end
					_G._bobberGoneTick = nil
					resetState()
				else
					_G._bobberGoneTick = nil
				end
			end
		end)
	end

	-- AutoReel
	do
		local LocalPlayer = player
		local hooked = false
		task.spawn(function()
			if hooked then return end
			local elapsed = 0
			while not ReplicatedStorage:FindFirstChild("client") and elapsed < 10 do
				task.wait(0.5); elapsed += 0.5
			end
			if not ReplicatedStorage:FindFirstChild("client") then return end
			local ok, controller = pcall(require, ReplicatedStorage.client.legacyControllers.ReelController)
			if not ok or not controller then return end
			local origStart = controller.StartReel
			hooked = true

			if controller.Update then
				local oldUpdate = controller.Update
				controller.Update = function(self, dt)
					local barMult = (_G.__var and _G.__var.barSize) or (_G.Config and _G.Config.barSize) or 1
					if barMult > 1 and self.barScale then self.barScale = math.clamp(self.barScale * barMult, 0.05, 1) end
					oldUpdate(self, dt)
					if _G.Config and _G.Config.AutoReel and _G.Config.ReelMode == "Legit" then
						self.fishPosition = self.barPosition
					end
				end
			end

			controller.StartReel = function(data)
				if not data or not _G.Config then return origStart(data) end
				local myTick = tick()
				_G.IsReeling = true
				_G.ReelStartTick = myTick

				if data.fish then
					local fish = data.fish
					local mutStr = tostring(fish.Mutation or ""):lower()
					local fishName = tostring(fish.Name or fish):lower()
					if mutStr:find("shady", 1, true) or mutStr:find("sludge", 1, true)
						or fishName:find("shady", 1, true) or fishName:find("sludge", 1, true) then
						_G.ShadyInInventory = true
						_G.LastShadyStartReelTime = tick()
					end
				end

				local okInst, inst = pcall(origStart, data)
				if not okInst or not inst then
					if _G.ReelStartTick == myTick then _G.IsReeling = false end
					return inst
				end

				local barMult = (_G.__var and _G.__var.barSize) or (_G.Config and _G.Config.barSize) or 1
				if barMult > 1 then
					pcall(function()
						if inst.barScale then inst.barScale = math.clamp(inst.barScale * barMult, 0.05, 1) end
					end)
				end
				_G.LastCatchTick = tick()

				if _G.Config.InstantReel or _G.Config.AutoPerfectCatch then
					local chance = type(_G.Config.PerfectCatchChance) == "number" and _G.Config.PerfectCatchChance
						or (type(_G.Config.perfectCastEnabled) == "number" and _G.Config.perfectCastEnabled or 100)
					inst.perfect = (math.random(100) <= chance)
					task.spawn(function()
						local char = LocalPlayer.Character
						if not char then return end
						if not char:GetAttribute("Reeling") then
							local t, reeling = 0, false
							local conn = char:GetAttributeChangedSignal("Reeling"):Connect(function() reeling = char:GetAttribute("Reeling") end)
							while not reeling and t < 3 do task.wait(0.05); t += 0.05 end
							conn:Disconnect()
						end
						if not inst.ready then
							local t, ready = 0, false
							if inst.OnReady then
								local conn = inst.OnReady:Connect(function() ready = true end)
								while not ready and t < 3 do task.wait(0.05); t += 0.05 end
								conn:Disconnect()
							else
								while not inst.ready and t < 3 do task.wait(0.05); t += 0.05 end
							end
						end
						if _G.Config.InstantReel then
							task.wait(0.28)
							inst.active = true; inst.ready = true; inst.progress = 100
							pcall(function()
								_G.LocalFishCaught = (_G.LocalFishCaught or 0) + 1
								_G.LocalCurrentStreak = (_G.LocalCurrentStreak or 0) + 1
								if inst.perfect then _G.LocalPerfectCatches = (_G.LocalPerfectCatches or 0) + 1 end
								if typeof(inst.Finish) == "function" then inst:Finish(true)
								elseif typeof(inst.EndMinigame) == "function" then inst:EndMinigame(true)
								elseif inst.OnReelFinished then inst.OnReelFinished:Fire(true) end
							end)
							task.wait(0.05)
							if _G.ReelStartTick == myTick then
								_G.IsReeling = false; _G.LastCatchTick = 0
								if _G.ResetAutoCastState then pcall(_G.ResetAutoCastState, true) end
							end
							return
						end
						if _G.ReelStartTick == myTick then _G.IsReeling = false end
					end)
					return inst
				end

				if _G.ReelStartTick == myTick then _G.IsReeling = false end
				return inst
			end

			task.spawn(function()
				while true do
					task.wait(5)
					if _G.IsReeling and _G.ReelStartTick and (tick() - _G.ReelStartTick > 10) then
						_G.IsReeling = false; _G.LastCatchTick = 0
						if _G.ResetAutoCastState then pcall(_G.ResetAutoCastState, true) end
					end
				end
			end)
		end)
	end

	-- AutoShake
	do
		task.spawn(function()
			while task.wait(0.01) do
				if _G.Config and _G.Config.AutoShake then
					local pg = player:FindFirstChild("PlayerGui")
					local shakeui = pg and pg:FindFirstChild("shakeui")
					local safezone = shakeui and shakeui:FindFirstChild("safezone")
					if safezone then
						for _, btn in ipairs(safezone:GetChildren()) do
							if (btn:IsA("ImageButton") or btn:IsA("TextButton")) and btn.Visible then
								pcall(function()
									if getconnections then
										for _, conn in ipairs(getconnections(btn.MouseButton1Click)) do conn:Fire() end
										for _, conn in ipairs(getconnections(btn.Activated)) do conn:Fire() end
									elseif firesignal then
										firesignal(btn.MouseButton1Click); firesignal(btn.Activated)
									end
								end)
							end
						end
					end
				end
			end
		end)
	end

	-- AutoMinigames (Nuke)
	do
		local AutoNukeEnabled = false
		local function pressButton(btn)
			if not btn then return end
			pcall(function()
				local mockInput = { UserInputType = Enum.UserInputType.MouseButton1 }
				if firesignal then
					pcall(function() firesignal(btn.Activated, mockInput) end)
					pcall(function() firesignal(btn.Activated) end)
					pcall(function() firesignal(btn.MouseButton1Click) end)
				end
				if getconnections then
					for _, c in pairs(getconnections(btn.Activated)) do pcall(function() c:Fire(mockInput) end) end
					for _, c in pairs(getconnections(btn.MouseButton1Click)) do pcall(function() c:Fire() end) end
				end
			end)
		end
		task.spawn(function()
			while true do
				task.wait(1)
				if AutoNukeEnabled and getgc and debug and debug.info and debug.setupvalue then
					pcall(function()
						for _, v in pairs(getgc(true)) do
							if type(v) == "function" and debug.info(v, "n") == "LoopMinigame" then
								while AutoNukeEnabled do
									if not pcall(function() debug.setupvalue(v, 13, workspace:GetServerTimeNow() - 10) end) then break end
									task.wait(0.05)
								end
							end
						end
					end)
				end
			end
		end)
		task.spawn(function()
			while true do
				task.wait()
				if AutoNukeEnabled then
					pcall(function()
						local pg = player:FindFirstChild("PlayerGui")
						local nukeGui = pg and pg:FindFirstChild("NukeMinigame")
						if nukeGui and nukeGui.Enabled then
							local center = nukeGui:FindFirstChild("Center")
							local marker = center and center:FindFirstChild("Marker")
							local pointer = marker and marker:FindFirstChild("Pointer")
							local frame = pointer and (pointer:FindFirstChild("Frame") or pointer)
							local leftBtn = center and center:FindFirstChild("Left")
							local rightBtn = center and center:FindFirstChild("Right")
							if pointer then
								local rot = pointer.Rotation
								if rot == 0 and frame then rot = frame.AbsoluteRotation end
								if rot < -5 then pressButton(rightBtn) elseif rot > 5 then pressButton(leftBtn) end
							end
						end
					end)
				end
			end
		end)
		_G.SetNukeEnabled = function(state) AutoNukeEnabled = state end
	end
end

-- ===== UI ARVANE =====
local rgb, px, dim = Color3.fromRGB, UDim2.fromOffset, UDim2.new
local center = Vector2.new(0.5, 0.5)
local full = UDim2.fromScale(1, 1)
local bold, medium, regular = Enum.Font.GothamBold, Enum.Font.GothamMedium, Enum.Font.Gotham
local C = {
	base = rgb(12, 15, 23), bar = rgb(17, 21, 31), card = rgb(24, 29, 42),
	hover = rgb(34, 41, 58), line = rgb(44, 51, 68), muted = rgb(166, 176, 198),
	text = rgb(241, 245, 255), dark = rgb(9, 15, 28), red = rgb(255, 128, 139),
	green = rgb(86, 224, 175),
}
local accents = {Biru = rgb(107, 170, 255), Ungu = rgb(183, 143, 255)}
local accent = accents.Biru
local settings = {Notifikasi = true, Suara = false, Animasi = true}
local themeUpdates, connections, syncRefreshers = {}, {}, {}
local currentPage, minimized, confirming, disposed = nil, false, false, false

local function new(class, parent, props)
	local obj = Instance.new(class)
	for key, value in pairs(props) do obj[key] = value end
	obj.Parent = parent
	return obj
end

local gui = new("ScreenGui", playerGui, {
	Name = "ArvaneUI", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

local function listen(signal, handler)
	table.insert(connections, signal:Connect(handler))
end
gui.Destroying:Connect(function()
	disposed = true
	for _, conn in ipairs(connections) do conn:Disconnect() end
end)

local function paint(update)
	table.insert(themeUpdates, update)
	update()
end

local function animate(obj, props, duration)
	if not settings.Animasi then
		for key, value in pairs(props) do obj[key] = value end
		return
	end
	Tweens:Create(obj, TweenInfo.new(duration or 0.15, Enum.EasingStyle.Quart), props):Play()
end

local function round(obj, radius) new("UICorner", obj, {CornerRadius = UDim.new(0, radius)}) end
local function outline(obj, color, transparency, thickness)
	return new("UIStroke", obj, {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = thickness or 1,
		Color = color or C.line, Transparency = transparency or 0,
	})
end
local function rect(parent, name, pos, size, color, radius)
	local f = new("Frame", parent, {
		Name = name, Position = pos, Size = size, BorderSizePixel = 0,
		BackgroundTransparency = color and 0 or 1, BackgroundColor3 = color or C.text,
	})
	if radius then round(f, radius) end
	return f
end
local function label(parent, text, pos, size, fontSize, color, font)
	return new("TextLabel", parent, {
		Name = "Label", Position = pos, Size = size, BackgroundTransparency = 1,
		Text = text, TextSize = fontSize, TextColor3 = color or C.text, Font = font or medium,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
end
local function button(parent, name, pos, size, color, radius)
	local b = new("TextButton", parent, {
		Name = name, Position = pos, Size = size, Text = "", AutoButtonColor = false,
		BorderSizePixel = 0, BackgroundTransparency = color and 0 or 1,
		BackgroundColor3 = color or C.card,
	})
	if radius then round(b, radius) end
	return b
end
local function hover(b, normal, over)
	local function enter() animate(b, {BackgroundColor3 = over}) end
	local function leave() animate(b, {BackgroundColor3 = normal}) end
	b.MouseEnter:Connect(enter); b.MouseLeave:Connect(leave)
	b.SelectionGained:Connect(enter); b.SelectionLost:Connect(leave)
end
local function action(parent, text, pos, size, callback)
	local b = button(parent, text, pos, size, accent, 9)
	local title = label(b, text, px(0, 0), full, 13, C.dark, bold)
	title.TextXAlignment = Enum.TextXAlignment.Center
	paint(function() b.BackgroundColor3 = accent end)
	b.AutoButtonColor = true
	b.Activated:Connect(callback)
	return b
end

local function icon(parent, kind, pos, color)
	local root = rect(parent, kind, pos, px(20, 20))
	root.AnchorPoint = center
	local function part(x, y, w, h, angle, hollow)
		local p = rect(root, "Ink", px(x, y), px(w, h), color or accent, 20)
		p.AnchorPoint, p.Rotation = center, angle or 0
		local stroke
		if hollow then p.BackgroundTransparency = 1; stroke = outline(p, color or accent, 0, 1.7) end
		if not color then paint(function() if stroke then stroke.Color = accent else p.BackgroundColor3 = accent end end) end
	end
	if kind == "Arvane" then part(6, 10, 4, 20, 24); part(14, 10, 4, 20, -24); part(11, 14, 7, 3, -20)
	elseif kind == "Beranda" then part(6, 6, 12, 2, -38); part(14, 6, 12, 2, 38); part(4, 13, 2, 10); part(16, 13, 2, 10); part(10, 17, 14, 2); part(10, 15, 2, 5)
	elseif kind == "Tema" then part(7, 7, 9, 9, 0, true); part(13, 13, 9, 9, 0, true)
	elseif kind == "Fitur" then for _, x in ipairs({5.5, 14.5}) do for _, y in ipairs({5.5, 14.5}) do part(x, y, 6, 6) end end
	elseif kind == "Pengaturan" then part(10, 6, 17, 2); part(10, 14, 17, 2); part(7, 6, 4, 7); part(13, 14, 4, 7)
	elseif kind == "Tentang" then part(10, 10, 16, 16, 0, true); part(10, 12, 2, 6); part(10, 6, 2.5, 2.5)
	elseif kind == "Pemain" then part(10, 5.5, 7, 7, 0, true); part(10, 15, 14, 6, 0, true)
	elseif kind == "Koordinat" then part(10, 10, 13, 13, 0, true); part(10, 10, 3, 3); for _, v in ipairs({2, 18}) do part(v, 10, 4, 2); part(10, v, 2, 4) end
	elseif kind == "Buka" then part(10, 8, 9, 2, 45); part(10, 13, 9, 2, -45)
	elseif kind == "Tutup" then part(10, 10, 15, 2, 45); part(10, 10, 15, 2, -45)
	elseif kind == "Kecilkan" then part(10, 10, 13, 2)
	end
	return root
end

local area = rect(gui, "SafeArea", px(0, 0), full)
local anchor = rect(area, "Anchor", UDim2.fromScale(0.5, 0.5), px(720, 405))
anchor.AnchorPoint = center
local fit = new("UIScale", anchor, {Scale = 1})
local window = rect(anchor, "Window", UDim2.fromScale(0.5, 0.5), full, C.base, 16)
window.AnchorPoint, window.Active = center, true
local zoom = new("UIScale", window, {Scale = 1})
outline(window, rgb(62, 71, 92))
local panel = rect(window, "Panel", px(0, 0), full)
local top = rect(panel, "Titlebar", px(0, 0), dim(1, 0, 0, 48), C.bar, 16)
rect(top, "Fill", px(0, 22), dim(1, 0, 0, 26), C.bar)
rect(top, "Line", px(0, 47), dim(1, 0, 0, 1), C.line)
local handle = rect(top, "Drag", px(0, 0), dim(1, -94, 1, -1))
handle.Active = true
icon(handle, "Arvane", px(26, 24))
label(handle, "ARVANE", px(46, 0), px(85, 48), 16, C.text, bold)
rect(handle, "Divider", px(128, 15), px(1, 18), C.line)
local pageTitle = label(handle, "", px(140, 0), dim(1, -140, 1, 0), 13, C.muted)
local identity = rect(handle, "Profile", dim(1, -169, 0, 0), px(169, 48))
local userName = label(identity, "@" .. player.Name, px(0, 0), px(131, 48), 12, C.muted)
userName.TextXAlignment = Enum.TextXAlignment.Right
local avatar = new("ImageLabel", identity, {
	Name = "Avatar", Size = px(29, 29), Position = px(140, 9),
	BackgroundColor3 = C.hover, BorderSizePixel = 0,
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150",
})
round(avatar, 16); outline(avatar)
local function windowButton(name, offset, tint, over)
	local b = button(top, name, dim(1, offset, 0, 4), px(40, 40), C.bar, 10)
	icon(b, name, px(20, 20), tint); hover(b, C.bar, over); return b
end
local hideBtn = windowButton("Kecilkan", -85, C.muted, C.hover)
local closeBtn = windowButton("Tutup", -44, C.red, rgb(64, 32, 45))

local nav = rect(panel, "Menu", px(0, 48), dim(0, 158, 1, -48))
local rule = rect(nav, "Line", dim(1, -1, 0, 10), dim(0, 1, 1, -20), C.line)
local content = rect(panel, "Content", px(172, 60), dim(1, -186, 1, -74))
local names = {"Beranda", "Tema", "Fitur", "Pengaturan", "Tentang"}
local tabs, pages = {}, {}
local orbitTween, reflow

-- Sub-menu di bawah tombol Fitur (muncul saat Fitur dipilih, hide saat tab lain dipilih)
local featureSubNames = {"Teleport", "Fishing", "Pengaturan"}
local featureSubMenu = rect(nav, "FiturSubMenu", px(16, 0), dim(1, -28, 0, 0), C.bar, 8)
featureSubMenu.Visible = false; featureSubMenu.ClipsDescendants = true
outline(featureSubMenu, C.line)
local featureSubTabs, featureSubFrames = {}, {}
local currentFeatureSub = "Teleport"

local function selectFeatureSub(subName)
	currentFeatureSub = subName
	for k, f in pairs(featureSubFrames) do f.Visible = (k == subName) end
	for k, item in pairs(featureSubTabs) do
		local active = (k == subName)
		item.btn.BackgroundColor3 = active and C.base:Lerp(accent, 0.2) or C.bar
		item.lbl.TextColor3 = active and accent or C.muted
		item.dot.Visible = active; item.dot.BackgroundColor3 = accent
	end
	if currentPage == "Fitur" then
		pageTitle.Text = "Fitur / " .. currentFeatureSub
	end
end

for i, subName in ipairs(featureSubNames) do
	local b = button(featureSubMenu, subName, px(6, 4 + (i - 1) * 30), dim(1, -12, 0, 26), C.bar, 6)
	local dot = rect(b, "Dot", dim(0, 4, 0.5, -5), px(2, 10), accent, 2)
	local lbl = label(b, subName, px(12, 0), dim(1, -16, 1, 0), 12, C.muted, medium)
	featureSubTabs[subName] = {btn = b, lbl = lbl, dot = dot}
	b.Activated:Connect(function() selectFeatureSub(subName) end)
end
paint(function() selectFeatureSub(currentFeatureSub) end)

local function syncOrbit()
	if settings.Animasi and currentPage == "Beranda" and not minimized and not confirming then orbitTween:Play() else orbitTween:Pause() end
end

local function showPage(name)
	if confirming or disposed then return end
	currentPage = name
	pageTitle.Text = (name == "Fitur") and ("Fitur / " .. currentFeatureSub) or name
	featureSubMenu.Visible = (name == "Fitur")
	for key, page in pairs(pages) do
		page.Visible = (key == name)
		tabs[key].update()
	end
	pages[name].CanvasPosition = Vector2.zero
	if reflow then reflow() end
	syncOrbit()
end

for i, name in ipairs(names) do
	local page = new("ScrollingFrame", content, {
		Name = name, Size = full, BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3,
		CanvasSize = px(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	})
	pages[name] = page
	local tab = button(nav, name, px(10, 12 + (i - 1) * 46), dim(1, -20, 0, 42), C.base, 9)
	local marker = rect(tab, "Selected", dim(0, 0, 0.5, -9), px(3, 18), accent, 3)
	local glyph = icon(tab, name, dim(0, 22, 0.5, 0), C.text)
	local title = label(tab, name, px(43, 0), dim(1, -44, 1, 0), 13, C.muted)
	local hovering = false
	local function update()
		local active = currentPage == name
		marker.Visible, marker.BackgroundColor3 = active, accent
		title.TextColor3 = active and accent or (hovering and C.text or C.muted)
		tab.BackgroundColor3 = active and C.base:Lerp(accent, 0.16) or (hovering and C.card or C.base)
		page.ScrollBarImageColor3 = accent
	end
	tabs[name] = {button = tab, title = title, icon = glyph, marker = marker, update = update}
	paint(update)
	tab.MouseEnter:Connect(function() hovering = true; update() end)
	tab.MouseLeave:Connect(function() hovering = false; update() end)
	tab.Activated:Connect(function() showPage(name) end)
end

-- Beranda
local home = pages.Beranda
local banner = rect(home, "Welcome", px(2, 2), dim(1, -5, 0, 150), Color3.new(1, 1, 1), 13)
banner.ClipsDescendants = true
local sky = new("UIGradient", banner, {Rotation = 12})
local rim = outline(banner)
local system = rect(banner, "Orbit", dim(1, -102, 0.5, 0), px(180, 180))
system.AnchorPoint = center
local artScale = new("UIScale", system, {Scale = 1})
local function disk(x, y, diameter, color, parent)
	local d = rect(parent or system, "Disk", px(x, y), px(diameter, diameter), color, diameter)
	d.AnchorPoint = center; return d
end
for i, diameter in ipairs({114, 156, 208}) do outline(disk(90, 90, diameter), C.text, 0.77 + i * 0.05) end
local planet = disk(90, 90, 84, Color3.new(1, 1, 1))
local surface = new("UIGradient", planet, {Rotation = 57}); outline(planet, C.text, 0.74)
local orbit = rect(system, "MoonOrbit", px(0, 0), full)
local moon = disk(32, 142, 16, Color3.new(1, 1, 1), orbit)
local moonSurface = new("UIGradient", moon, {Rotation = 74})
orbitTween = Tweens:Create(orbit, TweenInfo.new(42, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Rotation = 360})
gui.Destroying:Connect(function() orbitTween:Cancel() end)
disk(142, 67, 6, C.text); disk(66, 16, 4, C.text, orbit)
for _, p in ipairs({{8, 63}, {145, 121}, {26, 104}, {166, 78}, {-21, 132}, {43, 42}}) do disk(p[1], p[2], 2, C.text).BackgroundTransparency = 0.3 end
for _, p in ipairs({{4, 91}, {132, 29}, {164, 141}}) do for _, size in ipairs({px(2, 12), px(10, 2)}) do rect(system, "Star", px(p[1], p[2]), size, C.text, 2).AnchorPoint = center end end
paint(function()
	local deep = accent == accents.Biru and rgb(43, 76, 201) or rgb(107, 52, 188)
	sky.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, C.bar:Lerp(deep, 0.14)), ColorSequenceKeypoint.new(0.78, C.base:Lerp(deep, 0.58)), ColorSequenceKeypoint.new(1, C.bar:Lerp(deep, 0.31))})
	surface.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, C.text), ColorSequenceKeypoint.new(0.28, accent), ColorSequenceKeypoint.new(0.56, deep), ColorSequenceKeypoint.new(0.92, C.base:Lerp(deep, 0.2)), ColorSequenceKeypoint.new(1, deep)})
	moonSurface.Color = ColorSequence.new(C.text, accent); rim.Color = C.base:Lerp(accent, 0.37)
end)
label(banner, "Selamat datang,", dim(0, 18, 0.5, -43), dim(1, -138, 0, 20), 14, C.text, regular)
local greeting = label(banner, player.DisplayName, dim(0, 17, 0.5, -22), dim(1, -190, 0, 38), 26, C.text, bold)
rect(banner, "Online", dim(0, 19, 0.5, 30), px(7, 7), C.green, 4)
local population = label(banner, "", dim(0, 33, 0.5, 22), dim(1, -148, 0, 22), 12, rgb(209, 220, 241))
local quickTitle = label(home, "Teleport", px(3, 168), dim(1, -6, 0, 22), 15, C.text, bold)
local shortcuts, shortcutIcons = {}, {}
for i, kind in ipairs({"Pemain", "Koordinat"}) do
	local b = button(home, kind, dim((i - 1) * 0.5, i == 1 and 2 or 5, 0, 200), dim(0.5, -8, 0, 96), C.card, 12)
	outline(b); hover(b, C.card, C.hover)
	local tile = rect(b, "Symbol", px(11, 10), px(36, 36), accent, 11); tile.BackgroundTransparency = 0.87
	paint(function() tile.BackgroundColor3 = accent end)
	icon(tile, kind, UDim2.fromScale(0.5, 0.5)); shortcutIcons[kind] = tile
	icon(b, "Buka", dim(1, -21, 0, 23), C.muted)
	label(b, kind == "Pemain" and "Ke pemain" or "Ke koordinat", dim(0, 13, 1, -34), dim(1, -20, 0, 23), 14, C.text, bold)
	shortcuts[kind] = b
end

-- Tema
label(pages.Tema, "Warna aksen", px(3, 3), dim(1, -8, 0, 26), 17, C.text, bold)
for i, name in ipairs({"Biru", "Ungu"}) do
	local color = accents[name]
	local b = button(pages.Tema, name, dim((i - 1) * 0.5, i == 1 and 2 or 6, 0, 44), dim(0.5, -9, 0, 147), C.card, 12)
	local border = outline(b)
	local sample = rect(b, "Preview", px(12, 12), dim(1, -24, 0, 84), C.base, 8)
	local chip = rect(sample, "Color", px(10, 10), dim(0.29, 0, 1, -20), color, 5)
	new("UIGradient", chip, {Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(147, 142, 217)), Rotation = 65})
	rect(sample, "Title", dim(0.29, 19, 0, 13), dim(0.45, -12, 0, 7), C.text, 4)
	rect(sample, "Text", dim(0.29, 19, 0, 28), dim(0.65, -25, 0, 5), C.line, 3)
	rect(sample, "Button", dim(0.29, 19, 0, 53), dim(0.65, -25, 0, 18), color, 5)
	label(b, name, px(14, 98), dim(1, -51, 0, 46), 14, C.text, bold)
	local circle = rect(b, "Radio", dim(1, -32, 0, 113), px(16, 16), C.base, 10)
	local ring = outline(circle); local selected = rect(circle, "On", px(3, 3), px(10, 10), color, 6)
	paint(function()
		selected.Visible = accent == color
		ring.Color = selected.Visible and color or C.muted
		border.Color = selected.Visible and color or C.line
		b.BackgroundColor3 = selected.Visible and C.card:Lerp(color, 0.09) or C.card
	end)
	b.Activated:Connect(function()
		if accent == color then return end
		accent = color
		for _, update in ipairs(themeUpdates) do update() end
	end)
end

-- ===== FITUR (3 SUB-TAB: Teleport, Fishing, Pengaturan) =====
local features = pages.Fitur
for _, subName in ipairs(featureSubNames) do
	local f = rect(features, subName .. "_Frame", px(2, 2), dim(1, -6, 0, 0))
	f.AutomaticSize = Enum.AutomaticSize.Y; f.Visible = (subName == "Teleport")
	new("UIListLayout", f, {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})
	featureSubFrames[subName] = f
end

-- Sub-tab Teleport
local tpFrame = featureSubFrames.Teleport
local tpCard = rect(tpFrame, "TpCard", px(0, 0), dim(1, 0, 0, 0), C.card, 11)
tpCard.AutomaticSize = Enum.AutomaticSize.Y; outline(tpCard)
new("UIPadding", tpCard, {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)})
new("UIListLayout", tpCard, {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})

local tpHeaderRow = rect(tpCard, "Header", px(0, 0), dim(1, 0, 0, 32))
tpHeaderRow.LayoutOrder = 1
local playerStatus = label(tpHeaderRow, "", px(0, 0), dim(1, -104, 1, 0), 12, C.muted)

local playerListFrame = rect(tpCard, "Players", px(0, 0), dim(1, 0, 0, 0))
playerListFrame.AutomaticSize = Enum.AutomaticSize.Y; playerListFrame.LayoutOrder = 2
new("UIListLayout", playerListFrame, {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder})

local coordCard = rect(tpFrame, "CoordCard", px(0, 0), dim(1, 0, 0, 0), C.card, 11)
coordCard.AutomaticSize = Enum.AutomaticSize.Y; outline(coordCard)
new("UIPadding", coordCard, {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)})
new("UIListLayout", coordCard, {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})
label(coordCard, "Teleport ke koordinat", px(0, 0), dim(1, 0, 0, 20), 13, C.text, bold).LayoutOrder = 1
local axisRow = rect(coordCard, "Axes", px(0, 0), dim(1, 0, 0, 36)); axisRow.LayoutOrder = 2
local inputs = {}
for i, axis in ipairs({"X", "Y", "Z"}) do
	local field = rect(axisRow, axis, dim((i - 1) / 3, (i - 1) * 3, 0, 0), dim(1 / 3, -6, 1, 0), C.base, 8)
	local border = outline(field)
	label(field, axis, px(8, 0), px(14, 36), 12, C.muted, bold)
	local box = new("TextBox", field, {
		Name = axis, Size = dim(1, -26, 1, 0), Position = px(22, 0), BackgroundTransparency = 1,
		Text = "", PlaceholderText = "0", PlaceholderColor3 = C.muted, TextColor3 = C.text,
		Font = medium, TextSize = 13, ClearTextOnFocus = false, ClipsDescendants = true,
	})
	box.Focused:Connect(function() border.Color = accent end)
	box.FocusLost:Connect(function() border.Color = C.line end)
	inputs[i] = box
end
local coordStatus = label(coordCard, "", px(0, 0), dim(1, 0, 0, 20), 12, C.muted); coordStatus.LayoutOrder = 4
local btnCoord = action(coordCard, "Teleport ke koordinat", px(0, 0), dim(1, 0, 0, 34), function()
	local xyz = {}
	for i, box in ipairs(inputs) do
		local n = tonumber(box.Text)
		if not n or n ~= n or math.abs(n) > 3.4028234663852886e38 then
			coordStatus.Text, coordStatus.TextColor3 = "Isi " .. box.Name .. " dengan angka valid.", C.red
			box:CaptureFocus(); return
		end
		xyz[i] = n
	end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then coordStatus.Text, coordStatus.TextColor3 = "Tunggu karakter muncul.", C.red; return end
	hrp.AssemblyLinearVelocity = Vector3.zero; hrp.CFrame = CFrame.new(xyz[1], xyz[2], xyz[3])
	coordStatus.Text = settings.Notifikasi and "Teleport berhasil." or ""; coordStatus.TextColor3 = C.green
end)
btnCoord.LayoutOrder = 3

local function teleportToPlayer(target)
	if target.Parent ~= Players then playerStatus.Text, playerStatus.TextColor3 = "Pemain sudah keluar.", C.red; return end
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	local myHRP = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp or not myHRP then playerStatus.Text, playerStatus.TextColor3 = "Karakter belum siap.", C.red; return end
	myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 3, 0))
	playerStatus.Text = settings.Notifikasi and ("Teleport ke " .. target.Name) or ""; playerStatus.TextColor3 = C.green
end

local function refreshPlayers(leaving)
	for _, c in ipairs(playerListFrame:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	local others = {}
	for _, p in ipairs(Players:GetPlayers()) do if p ~= player and p ~= leaving then table.insert(others, p) end end
	table.sort(others, function(a, b) return a.Name:lower() < b.Name:lower() end)
	population.Text = tostring(#others + 1) .. " pemain di server"
	playerStatus.Text, playerStatus.TextColor3 = #others .. " pemain lain", C.muted
	if #others == 0 then
		label(playerListFrame, "Belum ada pemain lain di server.", px(0, 0), dim(1, 0, 0, 28), 12, C.muted, regular)
		return
	end
	for i, p in ipairs(others) do
		local b = button(playerListFrame, p.Name, px(0, 0), dim(1, 0, 0, 34), C.bar, 8)
		b.LayoutOrder = i; hover(b, C.bar, C.hover)
		label(b, p.DisplayName .. "  @" .. p.Name, px(10, 0), dim(1, -36, 1, 0), 12)
		icon(b, "Buka", dim(1, -16, 0.5, 0), C.muted)
		b.Activated:Connect(function() teleportToPlayer(p) end)
	end
end
action(tpHeaderRow, "Perbarui", dim(1, -96, 0, 0), px(96, 32), function()
	refreshPlayers()
	playerStatus.Text, playerStatus.TextColor3 = "Daftar diperbarui.", C.muted
end)
listen(Players.PlayerAdded, function() refreshPlayers() end)
listen(Players.PlayerRemoving, function() refreshPlayers() end)
refreshPlayers()

shortcuts.Pemain.Activated:Connect(function() selectFeatureSub("Teleport"); showPage("Fitur") end)
shortcuts.Koordinat.Activated:Connect(function() selectFeatureSub("Teleport"); showPage("Fitur") end)

-- Sub-tab Fishing (sinkron dengan im.lua + fitur lanjutan)
local fishFrame = featureSubFrames.Fishing
local fishCard = rect(fishFrame, "FishCard", px(0, 0), dim(1, 0, 0, 0), C.card, 11)
fishCard.AutomaticSize = Enum.AutomaticSize.Y; outline(fishCard)
new("UIPadding", fishCard, {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)})
new("UIListLayout", fishCard, {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})

local function addFeatureToggle(parent, text, getter, setter, order)
	local row = button(parent, text, px(0, 0), dim(1, 0, 0, 38), C.bar, 8)
	row.LayoutOrder = order; hover(row, C.bar, C.hover)
	label(row, text, px(12, 0), dim(1, -68, 1, 0), 13)
	local sw = rect(row, "Switch", dim(1, -54, 0.5, -10), px(42, 20), C.line, 10)
	local knob = rect(sw, "Knob", px(3, 3), px(14, 14), C.text, 7)
	local function render()
		local on = getter()
		animate(sw, {BackgroundColor3 = on and accent or C.line})
		animate(knob, {Position = px(on and 25 or 3, 3), BackgroundColor3 = on and C.dark or C.text})
	end
	paint(render); table.insert(syncRefreshers, render)
	row.Activated:Connect(function() setter(not getter()); render() end)
end

addFeatureToggle(fishCard, "Auto Cast", function() return _G.Config.AutoCast end, function(v)
	_G.Config.AutoCast = v; if not v and _G.ResetAutoCastState then pcall(_G.ResetAutoCastState) end; saveConfig()
end, 1)
addFeatureToggle(fishCard, "Auto Shake", function() return _G.Config.AutoShake end, function(v) _G.Config.AutoShake = v; saveConfig() end, 2)
addFeatureToggle(fishCard, "Instant Bobber", function() return _G.Config.InstantCast end, function(v) _G.Config.InstantCast = v; saveConfig() end, 3)
addFeatureToggle(fishCard, "Auto Reel", function() return _G.Config.AutoReel end, function(v) _G.Config.AutoReel = v; _G.Config.InstantReel = v; saveConfig() end, 4)
addFeatureToggle(fishCard, "Auto Perfect Catch", function() return _G.Config.AutoPerfectCatch end, function(v) _G.Config.AutoPerfectCatch = v; saveConfig() end, 5)
local nukeState = false
addFeatureToggle(fishCard, "Auto Minigame", function() return nukeState end, function(v)
	nukeState = v; if _G.SetNukeEnabled then _G.SetNukeEnabled(v) end
end, 6)
addFeatureToggle(fishCard, "Auto Sell", function() return _G.Config.AutoSell end, function(v) _G.Config.AutoSell = v; saveConfig() end, 7)
addFeatureToggle(fishCard, "Auto Buy Rod", function() return _G.Config.AutoBuyRod end, function(v) _G.Config.AutoBuyRod = v; saveConfig() end, 8)
addFeatureToggle(fishCard, "Break Streak", function() return _G.Config.BreakStreakEnabled end, function(v) _G.Config.BreakStreakEnabled = v; saveConfig() end, 9)

-- Sub-tab Pengaturan (di dalam Fitur)
local fSetFrame = featureSubFrames.Pengaturan
local fSetCard = rect(fSetFrame, "FishSettingsCard", px(0, 0), dim(1, 0, 0, 0), C.card, 11)
fSetCard.AutomaticSize = Enum.AutomaticSize.Y; outline(fSetCard)
new("UIPadding", fSetCard, {PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)})
new("UIListLayout", fSetCard, {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})

local function makeFeatureSlider(parent, title, minV, maxV, step, suffix, order, getter, setter)
	local row = rect(parent, title, px(0, 0), dim(1, 0, 0, 44))
	row.LayoutOrder = order
	label(row, title, px(0, 0), dim(1, -76, 0, 18), 13)
	local valLbl = label(row, "", dim(1, -72, 0, 0), px(72, 18), 13, accent, bold)
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	paint(function() valLbl.TextColor3 = accent end)

	local track = rect(row, "Track", px(0, 24), dim(1, 0, 0, 8), C.base, 4)
	local fill = rect(track, "Fill", px(0, 0), dim(0, 0, 1, 0), accent, 4)
	paint(function() fill.BackgroundColor3 = accent end)

	local dragging = false
	local function render()
		local v = math.clamp(tonumber(getter()) or minV, minV, maxV)
		local pct = (maxV == minV) and 0 or ((v - minV) / (maxV - minV))
		fill.Size = dim(pct, 0, 1, 0)
		valLbl.Text = tostring(v) .. (suffix or "")
	end
	local function applyFromX(x)
		local w = track.AbsoluteSize.X
		if w <= 0 then return end
		local pct = math.clamp((x - track.AbsolutePosition.X) / w, 0, 1)
		local raw = minV + pct * (maxV - minV)
		local snapped = math.clamp(math.floor(raw / step + 0.5) * step, minV, maxV)
		setter(snapped)
		render()
	end
	track.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true; applyFromX(i.Position.X)
		end
	end)
	listen(Input.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			applyFromX(i.Position.X)
		end
	end)
	listen(Input.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	table.insert(syncRefreshers, render)
	render()
end

makeFeatureSlider(fSetCard, "Perfect Catch %", 0, 100, 1, "%", 1,
	function() return _G.Config.PerfectCatchChance end,
	function(v) _G.Config.PerfectCatchChance = v; saveConfig() end
)
makeFeatureSlider(fSetCard, "Bar Size", 1, 3, 0.1, "x", 2,
	function() return _G.Config.barSize end,
	function(v) _G.Config.barSize = v; _G.__var.barSize = v; saveConfig() end
)
makeFeatureSlider(fSetCard, "Break Streak Count", 1, 50, 1, "", 3,
	function() return _G.Config.BreakStreakCount end,
	function(v) _G.Config.BreakStreakCount = v; saveConfig() end
)

local cfgStatus = label(fSetCard, "", px(0, 0), dim(1, 0, 0, 18), 12, C.muted)
cfgStatus.LayoutOrder = 4
local cfgRow = rect(fSetCard, "ConfigButtons", px(0, 0), dim(1, 0, 0, 34))
cfgRow.LayoutOrder = 5

local bSave = action(cfgRow, "Save", dim(0, 0, 0, 0), dim(0.33, -4, 1, 0), function()
	saveConfig()
	cfgStatus.Text, cfgStatus.TextColor3 = "Config disimpan.", C.green
end)
local bLoad = action(cfgRow, "Load", dim(0.33, 2, 0, 0), dim(0.33, -4, 1, 0), function()
	loadConfig()
	for _, fn in ipairs(syncRefreshers) do pcall(fn) end
	cfgStatus.Text, cfgStatus.TextColor3 = "Config dimuat.", C.green
end)
local bReset = action(cfgRow, "Reset", dim(0.66, 4, 0, 0), dim(0.34, -4, 1, 0), function()
	resetConfig()
	for _, fn in ipairs(syncRefreshers) do pcall(fn) end
	cfgStatus.Text, cfgStatus.TextColor3 = "Config direset.", C.muted
end)
bSave.AutoButtonColor, bLoad.AutoButtonColor, bReset.AutoButtonColor = false, false, false

-- Extra loops (Auto Sell, Auto Buy Rod & Bar GUI Scale)
if not _G.__ArvaneExtraLoopsLoaded then
	_G.__ArvaneExtraLoopsLoaded = true

	local function triggerPrompt(prompt)
		pcall(function()
			if fireproximityprompt then
				fireproximityprompt(prompt)
			elseif prompt.InputHoldBegin and prompt.InputHoldEnd then
				prompt:InputHoldBegin()
				task.wait(prompt.HoldDuration or 0.1)
				prompt:InputHoldEnd()
			end
		end)
	end

	task.spawn(function()
		while true do
			task.wait(15)
			if _G.Config and _G.Config.AutoSell then
				pcall(function()
					local ev = ReplicatedStorage:FindFirstChild("events")
					local rem = (ev and (ev:FindFirstChild("sellall") or ev:FindFirstChild("SellAll")))
						or ReplicatedStorage:FindFirstChild("SellAll")
					if rem and rem:IsA("RemoteFunction") then rem:InvokeServer()
					elseif rem and rem:IsA("RemoteEvent") then rem:FireServer() end
				end)
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(10)
			if _G.Config and _G.Config.AutoBuyRod then
				pcall(function()
					local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if hrp then
						for _, p in ipairs(workspace:GetDescendants()) do
							if p:IsA("ProximityPrompt") and (p.ActionText:lower():find("rod") or p.ActionText:lower():find("buy")) then
								local part = p.Parent:IsA("BasePart") and p.Parent or p.Parent:FindFirstChildWhichIsA("BasePart")
								if part and (hrp.Position - part.Position).Magnitude <= (p.MaxActivationDistance + 5) then
									triggerPrompt(p)
								end
							end
						end
					end
					local ev = ReplicatedStorage:FindFirstChild("events")
					local rem = ev and (ev:FindFirstChild("buyrod") or ev:FindFirstChild("Purchase"))
					if rem and rem:IsA("RemoteFunction") then rem:InvokeServer()
					elseif rem and rem:IsA("RemoteEvent") then rem:FireServer() end
				end)
			end
		end
	end)

	listen(RunService.RenderStepped, function()
		if not (_G.Config and _G.Config.AutoReel) then return end
		local barMult = tonumber((_G.__var and _G.__var.barSize) or _G.Config.barSize) or 1
		if barMult <= 1 then return end
		local rGui = playerGui:FindFirstChild("reel") or playerGui:FindFirstChild("Reel")
		if not (rGui and rGui:IsA("ScreenGui") and rGui.Enabled) then return end
		pcall(function()
			for _, obj in ipairs(rGui:GetDescendants()) do
				if obj:IsA("GuiObject") then
					local n = obj.Name:lower()
					if (n == "playerbar" or n == "player_bar" or n == "whitebar" or n == "catchbar") and not obj:FindFirstChild("fish") then
						local base = obj:GetAttribute("BaseSizeXScale")
						if not base and obj.Size.X.Scale > 0 then
							base = obj.Size.X.Scale
							obj:SetAttribute("BaseSizeXScale", base)
						end
						if base then
							obj.Size = UDim2.new(math.clamp(base * barMult, 0.02, 1), obj.Size.X.Offset, obj.Size.Y.Scale, obj.Size.Y.Offset)
						end
					end
				end
			end
		end)
	end)
end

-- Pengaturan global
local function toggle(name, order)
	local b = button(pages.Pengaturan, name, px(2, 2 + (order - 1) * 66), dim(1, -6, 0, 56), C.card, 11)
	outline(b); hover(b, C.card, C.hover)
	label(b, name, px(15, 0), dim(1, -88, 1, 0), 14)
	local sw = rect(b, "Switch", dim(1, -58, 0.5, -12), px(44, 24), C.line, 12)
	local knob = rect(sw, "Knob", px(3, 3), px(18, 18), C.text, 10)
	local function render()
		local on = settings[name]
		animate(sw, {BackgroundColor3 = on and accent or C.line})
		animate(knob, {Position = px(on and 23 or 3, 3), BackgroundColor3 = on and C.dark or C.text})
	end
	paint(render)
	b.Activated:Connect(function()
		settings[name] = not settings[name]; render()
		if name == "Animasi" then syncOrbit() end
	end)
end
toggle("Notifikasi", 1); toggle("Suara", 2); toggle("Animasi", 3)

local about = pages.Tentang
icon(about, "Arvane", px(14, 20))
label(about, "ARVANE", px(35, 2), dim(1, -38, 0, 36), 18, C.text, bold)
for i, tip in ipairs({
	{"Geser panel", "Tarik bagian judul untuk memindahkan panel."},
	{"Kecilkan panel", "Tekan tombol minus. Ketuk logo Arvane untuk membukanya lagi."},
	{"Tutup panel", "Setelah ditutup, panel baru muncul saat kamu masuk lagi."},
}) do
	local y = 52 + (i - 1) * 76
	label(about, tip[1], px(4, y), dim(1, -10, 0, 20), 14, C.text, bold)
	local desc = label(about, tip[2], px(4, y + 23), dim(1, -12, 0, 49), 13, C.muted, regular)
	desc.TextWrapped, desc.TextYAlignment = true, Enum.TextYAlignment.Top
end

-- Restore & Confirm
local restore = button(area, "Restore", dim(0, 35, 0.5, 0), px(48, 48), C.bar, 14)
restore.AnchorPoint, restore.Visible = center, false
local restoreBorder = outline(restore, accent, 0.14, 1.4); paint(function() restoreBorder.Color = accent end)
icon(restore, "Arvane", px(24, 24)); hover(restore, C.bar, C.hover)
local function setMinimized(value)
	if disposed or confirming or minimized == value then return end
	minimized = value; syncOrbit()
	restore.Visible, window.Visible = value, not value
	if value then
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window) then GuiService.SelectedObject = restore end
	else
		zoom.Scale = 0.95; animate(zoom, {Scale = 1}, 0.19)
		if GuiService.SelectedObject == restore then GuiService.SelectedObject = hideBtn end
	end
end
hideBtn.Activated:Connect(function() setMinimized(true) end)

local modal = button(window, "Confirm", px(0, 0), full, rgb(3, 5, 10), 16)
modal.Visible, modal.ZIndex, modal.BackgroundTransparency, modal.Selectable = false, 10, 0.22, false
local dialog = rect(modal, "Dialog", UDim2.fromScale(0.5, 0.5), px(286, 163), C.card, 14)
dialog.AnchorPoint, dialog.Active = center, true; outline(dialog, C.line)
local dialogScale = new("UIScale", dialog, {Scale = 1})
label(dialog, "Tutup Arvane?", px(18, 15), px(250, 27), 18, C.text, bold)
local hint = label(dialog, "Masuk lagi ke game untuk membuka panel setelah ditutup.", px(18, 45), px(250, 45), 13, C.muted, regular); hint.TextWrapped = true
local function dialogButton(text, x, bg, fg, over)
	local b = button(dialog, text, px(x, 105), px(120, 42), bg, 9)
	label(b, text, px(0, 0), full, 14, fg, bold).TextXAlignment = Enum.TextXAlignment.Center; hover(b, bg, over); return b
end
local cancel = dialogButton("Batal", 18, C.hover, C.text, C.line)
local confirm = dialogButton("Tutup", 148, C.red, C.dark, rgb(255, 157, 166))
local function setConfirm(open)
	if disposed or minimized or confirming == open then return end
	confirming, modal.Visible = open, open; syncOrbit(); panel.Interactable = not open
	if GuiService.SelectedObject then GuiService.SelectedObject = open and cancel or closeBtn end
	if open then dialogScale.Scale = 0.94; animate(dialogScale, {Scale = 1}, 0.16) end
end
closeBtn.Activated:Connect(function() setConfirm(true) end)
cancel.Activated:Connect(function() setConfirm(false) end)
confirm.Activated:Connect(function() if confirming then gui:Destroy() end end)

local drag
local function bounded(target, point)
	local size = area.AbsoluteSize
	local halfX = target == anchor and anchor.Size.X.Offset * fit.Scale / 2 or 24
	local halfY = target == anchor and anchor.Size.Y.Offset * fit.Scale / 2 or 24
	local marginX, marginY = math.min(halfX + 5, size.X / 2), math.min(halfY + 5, size.Y / 2)
	target.Position = px(math.clamp(point.X, marginX, size.X - marginX), math.clamp(point.Y, marginY, size.Y - marginY))
end

reflow = function()
	local size = area.AbsoluteSize
	if size.X < 1 or size.Y < 1 then return end
	drag = nil
	local availableW, availableH = math.max(1, size.X - 16), math.max(1, size.Y - 16)
	local compact = availableW < 550 and availableH > availableW * 0.82
	local w, h
	if compact then
		w, h = math.clamp(availableW, 320, 470), math.clamp(availableH, 370, 518)
	else
		w = math.clamp(math.floor(math.min(availableW * 0.86, availableH * 1.5)), 560, 720)
		h = math.floor(w * 9 / 16 + 0.5)
	end
	fit.Scale = math.min(1, availableW / w, availableH / h)
	anchor.Size = px(w, h)
	bounded(anchor, size / 2); bounded(restore, Vector2.new(35, size.Y / 2))
	identity.Visible = not compact
	local side = w < 630 and 143 or 158
	if compact then
		nav.Position, nav.Size = dim(0, 8, 1, -65), dim(1, -16, 0, 61)
		rule.Position, rule.Size = px(0, 0), dim(1, 0, 0, 1)
		content.Position, content.Size = px(10, 59), dim(1, -20, 1, -132)
	else
		nav.Position, nav.Size = px(0, 48), dim(0, side, 1, -48)
		rule.Position, rule.Size = dim(1, -1, 0, 10), dim(0, 1, 1, -20)
		content.Position, content.Size = px(side + 12, 60), dim(1, -side - 24, 1, -72)
	end
	local subOpen = (currentPage == "Fitur")
	local subH = #featureSubNames * 30 + 10
	for i, name in ipairs(names) do
		local item = tabs[name]; local b, title = item.button, item.title
		if compact then
			b.Position, b.Size = dim((i - 1) / 5, 1, 0, 6), dim(0.2, -2, 0, 51)
			item.icon.Position = dim(0.5, 0, 0, 16)
			item.marker.Position, item.marker.Size = dim(0.5, -9, 0, 0), px(18, 3)
			title.Position, title.Size, title.TextSize = px(0, 29), dim(1, 0, 0, 18), 11
			title.TextXAlignment = Enum.TextXAlignment.Center
			title.Text = name == "Pengaturan" and "Setelan" or name
		else
			local extraY = (subOpen and i > 3) and subH or 0
			b.Position, b.Size = px(9, 12 + (i - 1) * 48 + extraY), dim(1, -18, 0, 43)
			item.icon.Position = dim(0, 21, 0.5, 0)
			item.marker.Position, item.marker.Size = dim(0, 0, 0.5, -9), px(3, 18)
			title.Position, title.Size, title.TextSize = px(40, 0), dim(1, -43, 1, 0), 13
			title.TextXAlignment, title.Text = Enum.TextXAlignment.Left, name
			if name == "Fitur" then
				featureSubMenu.Position = px(16, 12 + i * 48 - 2)
				featureSubMenu.Size = dim(1, -28, 0, subH)
			end
		end
	end
	if compact and subOpen then
		featureSubMenu.Position = px(8, -subH - 4)
		featureSubMenu.Size = dim(1, -16, 0, subH)
	end
	local bodyHeight = h - (compact and 132 or 72)
	local bodyWidth = w - (compact and 20 or side + 24)
	local heroH = math.floor(bodyHeight * 0.53)
	banner.Size = dim(1, -5, 0, heroH)
	artScale.Scale = math.min(1.18, heroH / 165, bodyWidth / 463)
	system.Position = dim(1, -100 * artScale.Scale, 0.5, 0)
	greeting.Size = dim(1, -24 - 172 * artScale.Scale, 0, 38)
	greeting.TextSize = math.clamp(math.floor(bodyWidth / 17), 19, 27)
	quickTitle.Position = px(3, heroH + 13)
	local shortcutH = bodyHeight - heroH - 46
	for kind, b in pairs(shortcuts) do
		b.Position = dim(b.Position.X.Scale, b.Position.X.Offset, 0, heroH + 42)
		b.Size = dim(0.5, -8, 0, shortcutH)
		local tile = shortcutIcons[kind]; local small = shortcutH < 87
		tile.Position = small and px(9, 9) or px(12, 12); tile.Size = small and px(27, 27) or px(38, 38)
		tile.BackgroundTransparency = small and 1 or 0.87
	end
end
area:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow)

local function beginDrag(surface, target)
	surface.InputBegan:Connect(function(input)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if drag or confirming or (not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
		local pos = target.Position
		drag = {input = input, touch = touch, start = input.Position, target = target, origin = Vector2.new(pos.X.Offset, pos.Y.Offset), moved = false}
	end)
end
beginDrag(handle, anchor); beginDrag(restore, restore)
listen(Input.InputChanged, function(input)
	if not drag or confirming then return end
	if drag.touch then if input ~= drag.input then return end elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
	local delta = input.Position - drag.start
	if not drag.moved and delta.Magnitude < 6 then return end
	drag.moved = true; bounded(drag.target, drag.origin + Vector2.new(delta.X, delta.Y))
end)
listen(Input.InputEnded, function(input)
	if not drag then return end
	if drag.touch then if input ~= drag.input then return end elseif input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local tap = drag.target == restore and not drag.moved; drag = nil
	if tap and input.UserInputState ~= Enum.UserInputState.Cancel then setMinimized(false) end
end)
listen(Input.WindowFocusReleased, function() drag = nil end)
restore.Activated:Connect(function(input) if input and input.KeyCode == Enum.KeyCode.ButtonA then setMinimized(false) end end)

reflow()
showPage("Beranda")
