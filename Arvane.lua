-- ARVANE • LocalScript di StarterPlayer > StarterPlayerScripts
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Tweens = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("ArvaneUI")
if oldGui then oldGui:Destroy() end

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
local themeUpdates, connections = {}, {}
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

-- Koneksi milik tombol ikut putus saat tombol dihapus. Hanya sinyal luar yang perlu dicatat.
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
	local tween = Tweens:Create(obj, TweenInfo.new(duration or 0.15, Enum.EasingStyle.Quart), props)
	tween:Play()
end

local function round(obj, radius)
	new("UICorner", obj, {CornerRadius = UDim.new(0, radius)})
end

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
	b.MouseEnter:Connect(enter)
	b.MouseLeave:Connect(leave)
	b.SelectionGained:Connect(enter)
	b.SelectionLost:Connect(leave)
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

-- Ikon 20 x 20 dari bentuk bawaan Roblox.
local function icon(parent, kind, pos, color)
	local root = rect(parent, kind, pos, px(20, 20))
	root.AnchorPoint = center
	local function part(x, y, w, h, angle, hollow)
		local p = rect(root, "Ink", px(x, y), px(w, h), color or accent, 20)
		p.AnchorPoint, p.Rotation = center, angle or 0
		local stroke
		if hollow then
			p.BackgroundTransparency = 1
			stroke = outline(p, color or accent, 0, 1.7)
		end
		if not color then
			paint(function()
				if stroke then stroke.Color = accent else p.BackgroundColor3 = accent end
			end)
		end
	end
	if kind == "Arvane" then
		part(6, 10, 4, 20, 24)
		part(14, 10, 4, 20, -24)
		part(11, 14, 7, 3, -20)
	elseif kind == "Beranda" then
		part(6, 6, 12, 2, -38)
		part(14, 6, 12, 2, 38)
		part(4, 13, 2, 10)
		part(16, 13, 2, 10)
		part(10, 17, 14, 2)
		part(10, 15, 2, 5)
	elseif kind == "Tema" then
		part(7, 7, 9, 9, 0, true)
		part(13, 13, 9, 9, 0, true)
	elseif kind == "Fitur" then
		for _, x in ipairs({5.5, 14.5}) do
			for _, y in ipairs({5.5, 14.5}) do part(x, y, 6, 6) end
		end
	elseif kind == "Pengaturan" then
		part(10, 6, 17, 2)
		part(10, 14, 17, 2)
		part(7, 6, 4, 7)
		part(13, 14, 4, 7)
	elseif kind == "Tentang" then
		part(10, 10, 16, 16, 0, true)
		part(10, 12, 2, 6)
		part(10, 6, 2.5, 2.5)
	elseif kind == "Pemain" then
		part(10, 5.5, 7, 7, 0, true)
		part(10, 15, 14, 6, 0, true)
	elseif kind == "Koordinat" then
		part(10, 10, 13, 13, 0, true)
		part(10, 10, 3, 3)
		for _, v in ipairs({2, 18}) do
			part(v, 10, 4, 2)
			part(10, v, 2, 4)
		end
	elseif kind == "Buka" then
		part(10, 8, 9, 2, 45)
		part(10, 13, 9, 2, -45)
	elseif kind == "Tutup" then
		part(10, 10, 15, 2, 45)
		part(10, 10, 15, 2, -45)
	elseif kind == "Kecilkan" then
		part(10, 10, 13, 2)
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
round(avatar, 16)
outline(avatar)
local function windowButton(name, offset, tint, over)
	local b = button(top, name, dim(1, offset, 0, 4), px(40, 40), C.bar, 10)
	icon(b, name, px(20, 20), tint)
	hover(b, C.bar, over)
	return b
end
local hideBtn = windowButton("Kecilkan", -85, C.muted, C.hover)
local closeBtn = windowButton("Tutup", -44, C.red, rgb(64, 32, 45))

local nav = rect(panel, "Menu", px(0, 48), dim(0, 158, 1, -48))
local rule = rect(nav, "Line", dim(1, -1, 0, 10), dim(0, 1, 1, -20), C.line)
local content = rect(panel, "Content", px(172, 60), dim(1, -186, 1, -74))
local names = {"Beranda", "Tema", "Fitur", "Pengaturan", "Tentang"}
local tabs, pages = {}, {}
local featureNames = {"Fishing", "Fishing Settings", "Teleport Player"}
local subnav = rect(nav, "Submenu", px(0, 0), px(0, 0))
subnav.Visible = false
local subTabs, featurePages = {}, {}
local currentFeature = featureNames[1]
local layoutNavigation, orbitTween, sliderInput

local function scrollPage(parent, name)
	local page = new("ScrollingFrame", parent, {
		Name = name, Size = full, BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3,
		CanvasSize = px(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	})
	paint(function() page.ScrollBarImageColor3 = accent end)
	return page
end
local coordinates = scrollPage(content, "Koordinat")

local function syncOrbit()
	if settings.Animasi and pages.Beranda.Visible and not minimized and not confirming then
		orbitTween:Play()
	else
		orbitTween:Pause()
	end
end

local function showPage(name, target)
	if confirming or disposed or minimized then return end
	sliderInput = nil
	currentPage = name
	local showCoordinates = name == "Beranda" and target == "Koordinat"
	if name == "Fitur" and target then currentFeature = target end
	coordinates.Visible = showCoordinates
	pageTitle.Text = showCoordinates and "Koordinat" or name
	for key, page in pairs(pages) do
		page.Visible = key == name and not showCoordinates
		tabs[key].update()
	end
	for key, page in pairs(featurePages) do
		page.Visible = name == "Fitur" and key == currentFeature
		subTabs[key].update()
	end
	local active = showCoordinates and coordinates or (name == "Fitur" and featurePages[currentFeature] or pages[name])
	active.CanvasPosition = Vector2.zero
	layoutNavigation()
	syncOrbit()
end

for i, name in ipairs(names) do
	if name == "Fitur" then
		pages[name] = rect(content, name, px(0, 0), full)
		pages[name].Visible = false
	else
		pages[name] = scrollPage(content, name)
	end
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
	end
	tabs[name] = {button = tab, title = title, icon = glyph, marker = marker, update = update}
	paint(update)
	tab.MouseEnter:Connect(function()
		hovering = true
		update()
	end)
	tab.MouseLeave:Connect(function()
		hovering = false
		update()
	end)
	tab.Activated:Connect(function() showPage(name) end)
end

local featureArrow = icon(tabs.Fitur.button, "Buka", dim(1, -17, 0.5, 0), C.muted)
new("UIScale", featureArrow, {Scale = 0.74})
for _, name in ipairs(featureNames) do
	featurePages[name] = scrollPage(pages.Fitur, name)
	local b = button(subnav, name, px(0, 0), full, C.base, 7)
	local dot = rect(b, "Dot", dim(0, 7, 0.5, -2), px(4, 4), C.line, 3)
	local text = label(b, name, px(17, 0), dim(1, -18, 1, 0), 12)
	local over = false
	local function update()
		local active = currentFeature == name
		dot.BackgroundColor3 = active and accent or C.line
		text.TextColor3 = active and accent or (over and C.text or C.muted)
		b.BackgroundColor3 = active and C.base:Lerp(accent, 0.10) or (over and C.card or C.base)
	end
	subTabs[name] = {button = b, title = text, dot = dot, update = update}
	paint(update)
	b.MouseEnter:Connect(function()
		over = true
		update()
	end)
	b.MouseLeave:Connect(function()
		over = false
		update()
	end)
	b.Activated:Connect(function() showPage("Fitur", name) end)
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
	d.AnchorPoint = center
	return d
end
for i, diameter in ipairs({114, 156, 208}) do
	outline(disk(90, 90, diameter), C.text, 0.77 + i * 0.05)
end
local planet = disk(90, 90, 84, Color3.new(1, 1, 1))
local surface = new("UIGradient", planet, {Rotation = 57})
outline(planet, C.text, 0.74)
local orbit = rect(system, "MoonOrbit", px(0, 0), full)
local moon = disk(32, 142, 16, Color3.new(1, 1, 1), orbit)
local moonSurface = new("UIGradient", moon, {Rotation = 74})
orbitTween = Tweens:Create(orbit, TweenInfo.new(42, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Rotation = 360})
gui.Destroying:Connect(function() orbitTween:Cancel() end)
disk(142, 67, 6, C.text)
disk(66, 16, 4, C.text, orbit)
for _, p in ipairs({{8, 63}, {145, 121}, {26, 104}, {166, 78}, {-21, 132}, {43, 42}}) do
	disk(p[1], p[2], 2, C.text).BackgroundTransparency = 0.3
end
for _, p in ipairs({{4, 91}, {132, 29}, {164, 141}}) do
	for _, size in ipairs({px(2, 12), px(10, 2)}) do
		rect(system, "Star", px(p[1], p[2]), size, C.text, 2).AnchorPoint = center
	end
end
paint(function()
	local deep = accent == accents.Biru and rgb(43, 76, 201) or rgb(107, 52, 188)
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.bar:Lerp(deep, 0.14)),
		ColorSequenceKeypoint.new(0.78, C.base:Lerp(deep, 0.58)),
		ColorSequenceKeypoint.new(1, C.bar:Lerp(deep, 0.31)),
	})
	surface.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.text),
		ColorSequenceKeypoint.new(0.28, accent),
		ColorSequenceKeypoint.new(0.56, deep),
		ColorSequenceKeypoint.new(0.92, C.base:Lerp(deep, 0.2)),
		ColorSequenceKeypoint.new(1, deep),
	})
	moonSurface.Color = ColorSequence.new(C.text, accent)
	rim.Color = C.base:Lerp(accent, 0.37)
end)

label(banner, "Selamat datang,", dim(0, 18, 0.5, -43), dim(1, -138, 0, 20), 14, C.text, regular)
local greeting = label(banner, player.DisplayName, dim(0, 17, 0.5, -22), dim(1, -190, 0, 38), 26, C.text, bold)
rect(banner, "Online", dim(0, 19, 0.5, 30), px(7, 7), C.green, 4)
local population = label(banner, "", dim(0, 33, 0.5, 22), dim(1, -148, 0, 22), 12, rgb(209, 220, 241))
local quickTitle = label(home, "Teleport", px(3, 168), dim(1, -6, 0, 22), 15, C.text, bold)
local shortcuts, shortcutIcons = {}, {}
for i, kind in ipairs({"Pemain", "Koordinat"}) do
	local b = button(home, kind, dim((i - 1) * 0.5, i == 1 and 2 or 5, 0, 200), dim(0.5, -8, 0, 96), C.card, 12)
	outline(b)
	hover(b, C.card, C.hover)
	local tile = rect(b, "Symbol", px(11, 10), px(36, 36), accent, 11)
	tile.BackgroundTransparency = 0.87
	paint(function() tile.BackgroundColor3 = accent end)
	icon(tile, kind, UDim2.fromScale(0.5, 0.5))
	shortcutIcons[kind] = tile
	icon(b, "Buka", dim(1, -21, 0, 23), C.muted)
	local title = kind == "Pemain" and "Ke pemain" or "Ke koordinat"
	label(b, title, dim(0, 13, 1, -34), dim(1, -20, 0, 23), 14, C.text, bold)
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
	local ring = outline(circle)
	local selected = rect(circle, "On", px(3, 3), px(10, 10), color, 6)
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

-- Teleport Player dari im.lua. Koordinat tetap terpisah di Beranda.
local people = featurePages["Teleport Player"]
shortcuts.Pemain.Activated:Connect(function() showPage("Fitur", "Teleport Player") end)
shortcuts.Koordinat.Activated:Connect(function() showPage("Beranda", "Koordinat") end)

local function sectionTitle(parent, text, width)
	return label(parent, text, px(3, 3), dim(1, width or -10, 0, 32), 16, C.text, bold)
end
sectionTitle(people, "Teleport Player", -130)
local playerStatus = label(people, "Siap", px(3, 41), dim(1, -12, 0, 26), 13, C.muted)
playerStatus.TextWrapped = true
local playerListFrame = rect(people, "Players", px(3, 74), dim(1, -10, 0, 0))
local empty = label(playerListFrame, "Tidak ada player lain", px(1, 0), dim(1, -2, 0, 40), 13, C.muted)
local coordPanel = rect(coordinates, "Body", px(3, 49), dim(1, -10, 0, 134))
sectionTitle(coordinates, "Koordinat", -112)
action(coordinates, "Kembali", dim(1, -105, 0, 2), px(100, 36), function() showPage("Beranda") end)
local coordStatus = label(coordPanel, "", px(1, 94), dim(1, -2, 0, 36), 12, C.muted)
coordStatus.TextWrapped = true

local function setStatus(output, message, good)
	output.Text = good and not settings.Notifikasi and "" or message
	output.TextColor3 = good and accent or C.muted
	if output == playerStatus then people.CanvasPosition = Vector2.zero end
end
paint(function()
	for _, output in ipairs({playerStatus, coordStatus}) do
		if output.TextColor3 ~= C.muted then output.TextColor3 = accent end
	end
end)
local function teleportTo(cf, output)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		setStatus(output, "Karakter belum siap", false)
		return false
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = cf
	setStatus(output, "Berhasil teleport", true)
	return true
end
local function teleportToPlayer(target)
	if target.Parent ~= Players then
		setStatus(playerStatus, "Player sudah keluar", false)
		return
	end
	local char = target.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		setStatus(playerStatus, target.Name .. " belum spawn", false)
		return
	end
	teleportTo(CFrame.new(hrp.Position + Vector3.new(0, 3, 0)), playerStatus)
end

local rows = {}
local function playerRow(p)
	local b = button(playerListFrame, p.Name, px(0, 0), dim(1, 0, 0, 44), C.card, 9)
	hover(b, C.card, C.hover)
	label(b, p.DisplayName .. "  (@" .. p.Name .. ")", px(12, 0), dim(1, -46, 1, 0), 13)
	icon(b, "Buka", dim(1, -18, 0.5, 0), C.muted)
	b.Activated:Connect(function() teleportToPlayer(p) end)
	return b
end
local function refreshPlayers(leaving)
	local others = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p ~= leaving then table.insert(others, p) end
	end
	table.sort(others, function(a, b) return a.Name:lower() < b.Name:lower() end)
	for p, row in pairs(rows) do
		if p == leaving or p.Parent ~= Players then
			row:Destroy()
			rows[p] = nil
		end
	end
	for i, p in ipairs(others) do
		rows[p] = rows[p] or playerRow(p)
		rows[p].Position = px(0, (i - 1) * 50)
	end
	population.Text = tostring(#others + 1) .. " pemain di server"
	empty.Visible = #others == 0
	playerListFrame.Size = dim(1, -10, 0, math.max(1, #others) * 50)
end
action(people, "Refresh Player", dim(1, -126, 0, 2), px(120, 38), function()
	refreshPlayers()
	setStatus(playerStatus, "Daftar diperbarui.", false)
end)
listen(Players.PlayerAdded, function() refreshPlayers() end)
listen(Players.PlayerRemoving, refreshPlayers)
refreshPlayers()

local inputs = {}
for i, axis in ipairs({"X", "Y", "Z"}) do
	local field = rect(coordPanel, axis, dim((i - 1) / 3, (i - 1) * 3, 0, 0), dim(1 / 3, -6, 0, 40), C.base, 8)
	local border = outline(field)
	label(field, axis, px(9, 0), px(14, 40), 12, C.muted, bold)
	local box = new("TextBox", field, {
		Name = axis, Size = dim(1, -30, 1, 0), Position = px(24, 0), BackgroundTransparency = 1,
		Text = "", PlaceholderText = "0", PlaceholderColor3 = C.muted, TextColor3 = C.text,
		Font = medium, TextSize = 14, ClearTextOnFocus = false, ClipsDescendants = true,
	})
	box.Focused:Connect(function() border.Color = accent end)
	box.FocusLost:Connect(function() border.Color = C.line end)
	inputs[i] = box
end

action(coordPanel, "Teleport ke koordinat", px(0, 50), dim(1, 0, 0, 40), function()
	local xyz = {}
	for i, box in ipairs(inputs) do
		local n = tonumber(box.Text)
		-- Koordinat CFrame harus muat dalam bilangan float 32-bit.
		if not n or n ~= n or math.abs(n) > 3.4028234663852886e38 then
			setStatus(coordStatus, "Isi " .. box.Name .. " dengan angka yang valid.", false)
			box:CaptureFocus()
			return
		end
		xyz[i] = n
	end
	teleportTo(CFrame.new(xyz[1], xyz[2], xyz[3]), coordStatus)
end)

-- Toggle yang sama untuk menu utama dan Fishing.
local function toggle(parent, text, state, key, y, height, onChange)
	local b = button(parent, text, px(2, y), dim(1, -8, 0, height), C.card, 10)
	outline(b)
	hover(b, C.card, C.hover)
	label(b, text, px(14, 0), dim(1, -82, 1, 0), 14)
	local track = rect(b, "Switch", dim(1, -56, 0.5, -11), px(42, 22), C.line, 11)
	local knob = rect(track, "Knob", px(3, 3), px(16, 16), C.text, 8)
	local function render()
		local on = state[key]
		animate(track, {BackgroundColor3 = on and accent or C.line})
		animate(knob, {Position = px(on and 23 or 3, 3), BackgroundColor3 = on and C.dark or C.text})
	end
	paint(render)
	b.Activated:Connect(function()
		state[key] = not state[key]
		render()
		if onChange then onChange(state[key]) end
	end)
end

for i, name in ipairs({"Notifikasi", "Suara", "Animasi"}) do
	toggle(pages.Pengaturan, name, settings, name, 2 + (i-1)*66, 56, function(on)
		if name == "Animasi" then syncOrbit() end
		print(name .. ":", on)
	end)
end

-- Pertahankan nama konfigurasi im.lua dan pilihan yang sudah ada.
local config = _G.Config or {}
_G.Config = config
local options = {
	{"Auto Cast", "AutoCast"}, {"Auto Shake", "AutoShake"},
	{"Instant Bobber", "InstantCast"}, {"Auto Reel", "AutoReel"},
	{"Auto Perfect Catch", "AutoPerfectCatch"}, {"Auto Minigame", "AutoMinigame"},
}
for _, option in ipairs(options) do
	if config[option[2]] == nil then config[option[2]] = false end
end
config.InstantReel = config.AutoReel

local fishing = featurePages.Fishing
local fishSettings = featurePages["Fishing Settings"]
sectionTitle(fishing, "Fishing")
sectionTitle(fishSettings, "Fishing Settings")
local fishStatus = label(fishing, "", px(3, 36), dim(1, -12, 0, 20), 12, C.muted, regular)
fishStatus.TextYAlignment = Enum.TextYAlignment.Top

local sliderCard = rect(fishSettings, "Perfect Catch", px(2, 48), dim(1, -8, 0, 104), C.card, 11)
outline(sliderCard)
label(sliderCard, "Perfect Catch", px(15, 7), dim(1, -94, 0, 32), 14, C.text, bold)
local valueLabel = label(sliderCard, "", dim(1, -77, 0, 7), px(62, 32), 15, accent, bold)
valueLabel.TextXAlignment = Enum.TextXAlignment.Right
local hit = button(sliderCard, "Slider", px(49, 44), dim(1, -98, 0, 46))
hit.Selectable = false
local bar = rect(hit, "Track", dim(0, 9, 0.5, -3), dim(1, -18, 0, 6), C.line, 4)
local fill = rect(bar, "Fill", px(0, 0), full, accent, 4)
local knob = rect(bar, "Thumb", UDim2.fromScale(1, 0.5), px(18, 18), C.text, 9)
knob.AnchorPoint = center
local edge = outline(knob, accent, 0, 2)
paint(function()
	valueLabel.TextColor3, fill.BackgroundColor3, edge.Color = accent, accent, accent
end)
local function setChance(n)
	local chance = math.clamp(math.floor(n + 0.5), 0, 100)
	config.PerfectCatchChance = chance
	valueLabel.Text = chance .. "%"
	fill.Size = UDim2.fromScale(chance / 100, 1)
	knob.Position = UDim2.fromScale(chance / 100, 0.5)
end
setChance(tonumber(config.PerfectCatchChance) or 100)
for _, step in ipairs({-1, 1}) do
	local pos = step < 0 and px(8, 47) or dim(1, -48, 0, 47)
	local b = button(sliderCard, step < 0 and "Minus" or "Plus", pos, px(40, 40), C.bar, 9)
	hover(b, C.bar, C.hover)
	label(b, step < 0 and "−" or "+", px(0, 0), full, 20, C.text, bold).TextXAlignment = Enum.TextXAlignment.Center
	b.Activated:Connect(function() setChance(config.PerfectCatchChance + step) end)
end
local function fromX(x)
	local width = bar.AbsoluteSize.X
	if width > 0 then setChance(100 * (x - bar.AbsolutePosition.X) / width) end
end
hit.InputBegan:Connect(function(input)
	if confirming or minimized or sliderInput then return end
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		sliderInput = input
		fromX(input.Position.X)
	end
end)
listen(Input.InputChanged, function(input)
	if not sliderInput then return end
	local mouse = sliderInput.UserInputType == Enum.UserInputType.MouseButton1
	if input == sliderInput or (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
		fromX(input.Position.X)
	end
end)
listen(Input.InputEnded, function(input)
	if input == sliderInput or (sliderInput and input.UserInputType == Enum.UserInputType.MouseButton1
		and sliderInput.UserInputType == Enum.UserInputType.MouseButton1) then
		sliderInput = nil
	end
end)
local help = label(fishSettings, "Aktifkan Auto Perfect Catch untuk memakai persentase ini.", px(4, 161), dim(1, -12, 0, 36), 13, C.muted, regular)
help.TextWrapped, help.TextYAlignment = true, Enum.TextYAlignment.Top

-- Controller Studio milik game dapat menyediakan BindableEvent "FishingAction" di Tool.
-- Hubungkan Event ke fungsi input manual yang sama. Bentuk pesan:
--   "Cast", targetAir (CFrame atau nil)  |  "Shake", tombol
--   "Reel", perfect (boolean atau nil)  |  "PerfectCatch", boolean
--   "Minigame", "Left" atau "Right"
-- Hasil tangkapan dan hadiah tetap ditentukan oleh server game.
local function equippedRod(char)
	if not char then return nil end
	local rod = char:FindFirstChildOfClass("Tool")
	if not rod then return nil end
	local name = rod.Name:lower()
	if rod:GetAttribute("FishingRod") or rod:FindFirstChild("FishingAction")
		or name:match("%f[%a]rod%f[%A]") or name:find("fishingrod", 1, true)
		or name:find("pancing", 1, true) then return rod end
	local stats = workspace:FindFirstChild("PlayerStats")
	for _, key in ipairs({player.Name, "T", player.Name, "Stats", "rod"}) do
		stats = stats and stats:FindFirstChild(key)
	end
	if stats and stats:IsA("StringValue") and stats.Value == rod.Name then return rod end
	return nil
end

local function waterTarget(hrp)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {workspace.Terrain}
	params.IgnoreWater = false
	local function sample(offset)
		local origin = hrp.Position + offset + Vector3.new(0, 50, 0)
		local hit = workspace:Raycast(origin, Vector3.new(0, -300, 0), params)
		if hit and hit.Material == Enum.Material.Water then
			return CFrame.new(hit.Position - Vector3.new(0, 3, 0))
		end
	end
	for _, distance in ipairs({10, 15, 20, 25, 30, 35, 45}) do
		local target = sample(hrp.CFrame.LookVector * distance)
		if target then return target end
	end
	for _, radius in ipairs({8, 16, 30, 40}) do
		for i = 0, 11 do
			local r = i * math.pi / 6
			local target = sample(Vector3.new(math.cos(r) * radius, 0, math.sin(r) * radius))
			if target then return target end
		end
	end
end

local function activeGui(parent, name)
	local root = parent:FindFirstChild(name)
	if root and root:IsA("ScreenGui") and root.Enabled then return root end
	if root and root:IsA("GuiObject") and root.Visible then return root end
	return nil
end

local rodInUse, lastBobber, lastButton, lastPosition, reelStart
local castDelay, sentReel, sentPerfect, noWater = 0, false, nil, false
local function resetFishing()
	rodInUse, lastBobber, lastButton, lastPosition, reelStart = nil, nil, nil, nil, nil
	castDelay, sentReel, sentPerfect, noWater = 0, false, nil, false
end

local function advanceFishing(dt)
	local char = player.Character
	local rod = equippedRod(char)
	if rod ~= rodInUse then
		resetFishing()
		rodInUse = rod
	end
	if not rod then
		fishStatus.Text = "Pegang pancing di dekat air."
		return
	end
	local event = rod:FindFirstChild("FishingAction")
	if event and not event:IsA("BindableEvent") then event = nil end
	local needsEvent = config.AutoShake or config.AutoReel or config.AutoPerfectCatch or config.AutoMinigame
	if needsEvent and not event then
		fishStatus.Text = "FishingAction belum terhubung."
	else
		fishStatus.Text = rod.Name
	end
	-- FishingUI dapat menunjuk ke ScreenGui pancing agar UI beberapa tool tidak tercampur.
	local reference = rod:FindFirstChild("FishingUI")
	local ui = reference and reference:IsA("ObjectValue") and reference.Value or playerGui
	local shake = activeGui(ui, "shakeui")
	local minigame = activeGui(ui, "NukeMinigame")
	local reeling = char:GetAttribute("Reeling") or activeGui(ui, "reel")
	local bobber = rod:FindFirstChild("bobber") or rod:FindFirstChild("Bobber")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	castDelay = math.max(0, castDelay - dt)
	if config.InstantCast and bobber and hrp and bobber ~= lastBobber then
		local target = waterTarget(hrp)
		noWater = not target
		if target and (bobber:IsA("BasePart") or bobber:IsA("Model")) then
			bobber:PivotTo(target)
		end
	end
	if noWater and bobber and config.InstantCast and not (needsEvent and not event) then
		fishStatus.Text = "Dekati air untuk Instant Bobber."
	end
	lastBobber = config.InstantCast and bobber or nil
	if config.AutoCast and hrp and rod.Enabled and not (bobber or shake or minigame or reeling)
		and castDelay <= 0 then
		castDelay = 1
		if event then
			event:Fire("Cast", config.InstantCast and waterTarget(hrp) or nil)
		else
			rod:Activate()
			rod:Deactivate()
		end
	end
	if not event then return end
	local zone = shake and shake:FindFirstChild("safezone")
	local target
	if config.AutoShake and zone and zone.Visible then
		for _, b in ipairs(zone:GetChildren()) do
			if b:IsA("GuiButton") and b.Visible and b.Active then
				target = b
				break
			end
		end
	end
	local pos = target and target.Position
	local shouldShake = target and (target ~= lastButton or pos ~= lastPosition)
	lastButton, lastPosition = target, pos
	if shouldShake then event:Fire("Shake", target) end

	if not reeling then
		reelStart, sentReel, sentPerfect = nil, false, nil
	elseif not sentReel then
		reelStart = (reelStart or 0) + dt
		if config.AutoPerfectCatch and sentPerfect == nil then
			sentPerfect = math.random(1, 100) <= config.PerfectCatchChance
			if not config.AutoReel then event:Fire("PerfectCatch", sentPerfect) end
		end
		if config.AutoReel and reelStart >= 0.28 then
			sentReel = true
			if not config.AutoPerfectCatch then sentPerfect = nil end
			event:Fire("Reel", sentPerfect)
		end
	end
	if config.AutoMinigame and minigame then
		local middle = minigame:FindFirstChild("Center")
		local marker = middle and middle:FindFirstChild("Marker")
		local pointer = marker and marker:FindFirstChild("Pointer")
		if pointer then
			local needle = pointer:FindFirstChild("Frame") or pointer
			local angle = pointer.Rotation ~= 0 and pointer.Rotation or needle.AbsoluteRotation
			angle = (angle + 180) % 360 - 180
			if math.abs(angle) > 5 then event:Fire("Minigame", angle < 0 and "Right" or "Left") end
		end
	end
end

local fishingLoop
local function stopFishing()
	if fishingLoop then fishingLoop:Disconnect() end
	fishingLoop = nil
	resetFishing()
end
local function syncFishing()
	local enabled = false
	for _, option in ipairs(options) do
		if config[option[2]] then
			enabled = true
			break
		end
	end
	if not enabled then
		stopFishing()
		fishStatus.Text = "Pegang pancing di dekat air."
	elseif _G.__ArvaneFishingLoaded then
		-- Hindari dua pengendali jika modul game sudah dijalankan terpisah.
		stopFishing()
		fishStatus.Text = "Controller Fishing sudah aktif."
	elseif not fishingLoop then
		local elapsed = 0
		fishingLoop = game:GetService("RunService").Heartbeat:Connect(function(dt)
			elapsed = elapsed + dt
			if disposed or elapsed < 0.1 then return end
			local delta = elapsed
			elapsed = 0
			advanceFishing(delta)
		end)
	end
end
gui.Destroying:Connect(function()
	stopFishing()
end)

for i, option in ipairs(options) do
	local name, key = option[1], option[2]
	toggle(fishing, name, config, key, 60 + (i - 1) * 46, 40, function(on)
		if key == "AutoReel" then config.InstantReel = on end
		if key == "AutoCast" and not on and type(_G.ResetAutoCastState) == "function" then
			_G.ResetAutoCastState()
		end
		if key == "AutoMinigame" and type(_G.SetNukeEnabled) == "function" then
			_G.SetNukeEnabled(on)
		end
		syncFishing()
	end)
end
syncFishing()

local about = pages.Tentang
icon(about, "Arvane", px(14, 20))
label(about, "ARVANE", px(35, 2), dim(1, -38, 0, 36), 18, C.text, bold)
local tips = {
	{"Geser panel", "Tarik bagian judul untuk memindahkan panel."},
	{"Kecilkan panel", "Tekan tombol minus. Ketuk logo Arvane untuk membukanya lagi."},
	{"Tutup panel", "Setelah ditutup, panel baru muncul saat kamu masuk lagi."},
}
for i, tip in ipairs(tips) do
	local y = 52 + (i - 1) * 76
	label(about, tip[1], px(4, y), dim(1, -10, 0, 20), 14, C.text, bold)
	local desc = label(about, tip[2], px(4, y + 23), dim(1, -12, 0, 49), 13, C.muted, regular)
	desc.TextWrapped, desc.TextYAlignment = true, Enum.TextYAlignment.Top
end

-- Tombol pemulihan tetap persegi dan bisa digeser.
local restore = button(area, "Restore", dim(0, 35, 0.5, 0), px(48, 48), C.bar, 14)
restore.AnchorPoint, restore.Visible = center, false
local restoreBorder = outline(restore, accent, 0.14, 1.4)
paint(function() restoreBorder.Color = accent end)
icon(restore, "Arvane", px(24, 24))
hover(restore, C.bar, C.hover)
local function setMinimized(value)
	if disposed or confirming or minimized == value then return end
	minimized, sliderInput = value, nil
	syncOrbit()
	restore.Visible, window.Visible = value, not value
	if value then
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window) then
			GuiService.SelectedObject = restore
		end
	else
		zoom.Scale = 0.95
		animate(zoom, {Scale = 1}, 0.19)
		if GuiService.SelectedObject == restore then GuiService.SelectedObject = hideBtn end
	end
end
hideBtn.Activated:Connect(function() setMinimized(true) end)

local modal = button(window, "Confirm", px(0, 0), full, rgb(3, 5, 10), 16)
modal.Visible, modal.ZIndex, modal.BackgroundTransparency, modal.Selectable = false, 10, 0.22, false
local dialog = rect(modal, "Dialog", UDim2.fromScale(0.5, 0.5), px(286, 163), C.card, 14)
dialog.AnchorPoint, dialog.Active = center, true
outline(dialog, C.line)
local dialogScale = new("UIScale", dialog, {Scale = 1})
label(dialog, "Tutup Arvane?", px(18, 15), px(250, 27), 18, C.text, bold)
local hint = label(dialog, "Masuk lagi ke game untuk membuka panel setelah ditutup.", px(18, 45), px(250, 45), 13, C.muted, regular)
hint.TextWrapped = true
local function dialogButton(text, x, bg, fg, over)
	local b = button(dialog, text, px(x, 105), px(120, 42), bg, 9)
	label(b, text, px(0, 0), full, 14, fg, bold).TextXAlignment = Enum.TextXAlignment.Center
	hover(b, bg, over)
	return b
end
local cancel = dialogButton("Batal", 18, C.hover, C.text, C.line)
local confirm = dialogButton("Tutup", 148, C.red, C.dark, rgb(255, 157, 166))
local function setConfirm(open)
	if disposed or minimized or confirming == open then return end
	confirming, modal.Visible, sliderInput = open, open, nil
	syncOrbit()
	panel.Interactable = not open
	if GuiService.SelectedObject then GuiService.SelectedObject = open and cancel or closeBtn end
	if open then
		dialogScale.Scale = 0.94
		animate(dialogScale, {Scale = 1}, 0.16)
	end
end
closeBtn.Activated:Connect(function() setConfirm(true) end)
cancel.Activated:Connect(function() setConfirm(false) end)
confirm.Activated:Connect(function()
	if confirming then gui:Destroy() end
end)

-- Posisi dibatasi area aman, termasuk setelah rotasi layar.
local drag
local function bounded(target, point)
	local size = area.AbsoluteSize
	local halfX = target == anchor and anchor.Size.X.Offset * fit.Scale / 2 or 24
	local halfY = target == anchor and anchor.Size.Y.Offset * fit.Scale / 2 or 24
	local marginX = math.min(halfX + 5, size.X / 2)
	local marginY = math.min(halfY + 5, size.Y / 2)
	target.Position = px(math.clamp(point.X, marginX, size.X - marginX), math.clamp(point.Y, marginY, size.Y - marginY))
end

local compact = false
local function sidebarWidth(w)
	return w < 630 and 152 or 163
end

-- Hitung posisi dari ukuran panel, tanpa mengubah posisi hasil drag saat pindah tab.
layoutNavigation = function()
	local w, h = anchor.Size.X.Offset, anchor.Size.Y.Offset
	local open = currentPage == "Fitur"
	subnav.Visible = open
	featureArrow.Visible = not compact
	featureArrow.Rotation = open and 90 or 0
	local step, subStep, topGap = 48, 35, 12
	if compact then
		local extra = open and 41 or 0
		nav.Position, nav.Size = dim(0, 8, 1, -65 - extra), dim(1, -16, 0, 61 + extra)
		rule.Position, rule.Size = px(0, 0), dim(1, 0, 0, 1)
		content.Position, content.Size = px(10, 59), dim(1, -20, 1, -132 - extra)
		subnav.Position, subnav.Size = px(0, 61), dim(1, 0, 0, 38)
	else
		local side = sidebarWidth(w)
		nav.Position, nav.Size = px(0, 48), dim(0, side, 1, -48)
		rule.Position, rule.Size = dim(1, -1, 0, 10), dim(0, 1, 1, -20)
		content.Position, content.Size = px(side + 12, 60), dim(1, -side - 24, 1, -72)
		if open then
			step = math.clamp(math.floor((h - 56) / 7.4), 35, 46)
			subStep = math.floor(step * 0.8)
			topGap = math.floor((h - 48 - 5 * step - 3 * subStep) / 2)
		end
		subnav.Position, subnav.Size = px(19, topGap + 3 * step), dim(1, -27, 0, 3 * subStep)
	end
	for i, name in ipairs(names) do
		local item = tabs[name]
		local b, title = item.button, item.title
		if compact then
			b.Position, b.Size = dim((i - 1) / 5, 1, 0, 6), dim(0.2, -2, 0, 51)
			item.icon.Position = dim(0.5, 0, 0, 16)
			item.marker.Position, item.marker.Size = dim(0.5, -9, 0, 0), px(18, 3)
			title.Position, title.Size, title.TextSize = px(0, 29), dim(1, 0, 0, 18), 11
			title.TextXAlignment = Enum.TextXAlignment.Center
			title.Text = name == "Pengaturan" and "Setelan" or name
		else
			local offset = open and i > 3 and 3 * subStep or 0
			b.Position, b.Size = px(9, topGap + (i - 1) * step + offset), dim(1, -18, 0, step - 3)
			item.icon.Position = dim(0, 21, 0.5, 0)
			item.marker.Position, item.marker.Size = dim(0, 0, 0.5, -9), px(3, 18)
			title.Position, title.Size, title.TextSize = px(40, 0), dim(1, -43, 1, 0), 13
			title.TextXAlignment, title.Text = Enum.TextXAlignment.Left, name
		end
	end
	local edges = {0, 0.26, 0.63, 1}
	for i, name in ipairs(featureNames) do
		local item = subTabs[name]
		local b, title = item.button, item.title
		item.dot.Visible = not compact
		if compact then
			b.Position, b.Size = dim(edges[i], 1, 0, 0), dim(edges[i+1] - edges[i], -2, 1, 0)
			title.Position, title.Size = px(0, 0), full
			title.TextSize, title.TextXAlignment = 11, Enum.TextXAlignment.Center
		else
			b.Position, b.Size = px(0, (i - 1) * subStep), dim(1, 0, 0, subStep - 2)
			title.Position, title.Size = px(17, 0), dim(1, -18, 1, 0)
			title.TextSize, title.TextXAlignment = 12, Enum.TextXAlignment.Left
		end
	end
end

local function reflow()
	local size = area.AbsoluteSize
	if size.X < 1 or size.Y < 1 then return end
	drag, sliderInput = nil, nil
	local availableW, availableH = math.max(1, size.X - 16), math.max(1, size.Y - 16)
	compact = availableW < 550 and availableH > availableW * 0.82
	local w, h
	if compact then
		w = math.clamp(availableW, 320, 470)
		h = math.clamp(availableH, 370, 518)
	else
		w = math.clamp(math.floor(math.min(availableW * 0.86, availableH * 1.5)), 560, 720)
		h = math.floor(w * 9 / 16 + 0.5)
	end
	fit.Scale = math.min(1, availableW / w, availableH / h)
	anchor.Size = px(w, h)
	bounded(anchor, size / 2)
	bounded(restore, Vector2.new(35, size.Y / 2))
	identity.Visible = not compact
	local side = sidebarWidth(w)
	layoutNavigation()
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
		local tile = shortcutIcons[kind]
		local small = shortcutH < 87
		tile.Position = small and px(9, 9) or px(12, 12)
		tile.Size = small and px(27, 27) or px(38, 38)
		tile.BackgroundTransparency = small and 1 or 0.87
	end
end
area:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow)

local function beginDrag(surface, target)
	surface.InputBegan:Connect(function(input)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if drag or sliderInput or confirming or (not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
		local pos = target.Position
		drag = {
			input = input, touch = touch, start = input.Position, target = target,
			origin = Vector2.new(pos.X.Offset, pos.Y.Offset), moved = false,
		}
	end)
end
beginDrag(handle, anchor)
beginDrag(restore, restore)
listen(Input.InputChanged, function(input)
	if not drag or confirming then return end
	if drag.touch then
		if input ~= drag.input then return end
	elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local delta = input.Position - drag.start
	if not drag.moved and delta.Magnitude < 6 then return end
	drag.moved = true
	bounded(drag.target, drag.origin + Vector2.new(delta.X, delta.Y))
end)
listen(Input.InputEnded, function(input)
	if not drag then return end
	if drag.touch and input ~= drag.input then return end
	if not drag.touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local tap = drag.target == restore and not drag.moved
	drag = nil
	if tap and input.UserInputState ~= Enum.UserInputState.Cancel then setMinimized(false) end
end)
listen(Input.WindowFocusReleased, function() drag, sliderInput = nil, nil end)
restore.Activated:Connect(function(input)
	if input and input.KeyCode == Enum.KeyCode.ButtonA then setMinimized(false) end
end)

reflow()
showPage("Beranda")
