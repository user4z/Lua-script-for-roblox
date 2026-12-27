-- FightMenu client
-- Put this in a LocalScript under StarterPlayer > StarterPlayerScripts

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- Config
local CONFIG = {
	Name = "FightMenu",
	Title = "FIGHT MENU v3",
	ToggleKey = Enum.KeyCode.RightShift,
	Width = 560, Height = 360,
	MinWidth = 420, MinHeight = 260,
	MaxWidth = 900, MaxHeight = 600,
	Tabs = { "Combat", "Misc", "Game Dumper", "Settings" },
	-- Speed Changer steps aside while your combat scripts set this attribute on a character
	PauseAttribute = "Stunned",
	-- Optional: "rbxassetid://..." of your punch animation, played by Fight Aura
	PunchAnimation = "",
}

local THEME = {
	Background = Color3.fromRGB(16, 13, 22),
	Sidebar = Color3.fromRGB(24, 18, 34),
	Panel = Color3.fromRGB(32, 24, 46),
	Accent = Color3.fromRGB(150, 80, 255),
	Pink = Color3.fromRGB(195, 135, 255),
	Text = Color3.fromRGB(240, 235, 250),
	Muted = Color3.fromRGB(160, 148, 180),
}

---------------------------------------------------------------- Helpers
local function create(className, props, parent)
	local object = Instance.new(className)
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function corner(object, radius)
	create("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, object)
end

local animationsOn = true

local function tween(object, duration, goal)
	if not animationsOn then
		for key, value in pairs(goal) do object[key] = value end
		return nil
	end
	local t = TweenService:Create(object, TweenInfo.new(duration, Enum.EasingStyle.Quad), goal)
	t:Play()
	return t
end

local function label(props, parent)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamMedium
	props.TextColor3 = props.TextColor3 or THEME.Text
	props.TextSize = props.TextSize or 14
	return create("TextLabel", props, parent)
end

local function button(props, parent)
	props.AutoButtonColor = false
	props.BorderSizePixel = 0
	props.Font = Enum.Font.GothamMedium
	props.TextColor3 = props.TextColor3 or THEME.Text
	props.TextSize = props.TextSize or 14
	local object = create("TextButton", props, parent)
	corner(object, 16)
	-- Glowing bubble outline with hover and click feedback
	local glow = create("UIStroke", {
		Color = THEME.Accent, Thickness = 1, Transparency = 0.45,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, object)
	local press = create("UIScale", {}, object)
	object.MouseEnter:Connect(function() tween(glow, 0.12, { Thickness = 2.5, Transparency = 0.1 }) end)
	object.MouseLeave:Connect(function()
		tween(glow, 0.12, { Thickness = 1, Transparency = 0.45 })
		tween(press, 0.1, { Scale = 1 })
	end)
	object.MouseButton1Down:Connect(function() tween(press, 0.08, { Scale = 0.96 }) end)
	object.MouseButton1Up:Connect(function() tween(press, 0.1, { Scale = 1 }) end)
	return object
end

---------------------------------------------------------------- Notifications
local notificationsOn = true
local toastHolder -- created in build()

local function notify(text, important)
	if not toastHolder or not (notificationsOn or important) then return end
	local toast = create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = THEME.Text, TextWrapped = true, Text = text,
	}, toastHolder)
	corner(toast, 10)
	create("UIStroke", { Color = THEME.Accent, Thickness = 1.5 }, toast)
	task.delay(4, function() toast:Destroy() end)
end

---------------------------------------------------------------- Connections
local connections = {}
local function connect(signal, callback)
	table.insert(connections, signal:Connect(callback))
end

---------------------------------------------------------------- Config registry
local configItems = {}

local function register(id, get, set)
	table.insert(configItems, { id = id, get = get, set = set, default = get() })
end

local function snapshot()
	local data = {}
	for _, item in ipairs(configItems) do data[item.id] = item.get() end
	return data
end

local function applyConfig(data)
	for _, item in ipairs(configItems) do
		local value = data[item.id]
		if value == nil then value = item.default end
		local ok, err = pcall(item.set, value)
		if not ok then warn("[FightMenu] Config " .. item.id .. ": " .. tostring(err)) end
	end
end

local function registerKey(id, get, set)
	register(id, function() return get().Name end, function(name) set(Enum.KeyCode[name]) end)
end

---------------------------------------------------------------- Feature UI helpers
local menuKey = CONFIG.ToggleKey
local waitingForKey = false

local function setupPage(page)
	create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 10),
	}, page)
	local order = 0
	return function(height)
		order = order + 1
		return create("Frame", {
			Size = UDim2.new(1, 0, 0, height or 32), BackgroundTransparency = 1, LayoutOrder = order,
		}, page)
	end
end

local function heading(row, text)
	return label({
		Text = text, Font = Enum.Font.GothamBold, TextColor3 = THEME.Pink,
		TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 1),
	}, row)
end

local function rowButtons(row, names)
	local result = {}
	for i, text in ipairs(names) do
		result[i] = button({
			Text = text, TextSize = 13, BackgroundColor3 = THEME.Panel,
			Position = UDim2.new((i - 1) / #names, 2, 0, 0),
			Size = UDim2.new(1 / #names, -4, 1, 0),
		}, row)
	end
	return result
end

local function toggleRow(row, text, onChange, initial)
	local enabled = initial == true
	local b = button({
		Text = "", BackgroundColor3 = THEME.Panel, Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	local track = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(40, 20), BackgroundColor3 = THEME.Background, BorderSizePixel = 0,
	}, b)
	corner(track, 10)
	local knob = create("Frame", {
		Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
	}, track)
	corner(knob, 8)

	local function paint()
		b.Text = "   " .. text .. (enabled and ": ON" or ": OFF")
		b.BackgroundColor3 = enabled and THEME.Accent or THEME.Panel
		track.BackgroundColor3 = enabled and THEME.Pink or THEME.Background
		tween(knob, 0.15, { Position = UDim2.fromOffset(enabled and 22 or 2, 2) })
	end

	local function set(value)
		if value == enabled then return end
		enabled = value
		paint()
		local ok, err = pcall(onChange, enabled)
		if not ok then warn("[FightMenu] " .. text .. ": " .. tostring(err)) end
	end
	connect(b.Activated, function() set(not enabled) end)
	paint()
	if text ~= "Menu Visible" then register("toggle:" .. text, function() return enabled end, set) end
	return set, function() return enabled end
end

-- Slider used by the new settings
local function sliderRow(addRow, page, makeDraggable, name, minimum, maximum, initial, onChange, unit)
	local value = initial
	local text = label({ Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1) }, addRow(18))
	local bar = create("Frame", {
		Position = UDim2.fromOffset(8, 7), Size = UDim2.new(1, -16, 0, 8),
		BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
	}, addRow(22))
	corner(bar, 4)
	local fill = create("Frame", { BackgroundColor3 = THEME.Pink, BorderSizePixel = 0 }, bar)
	corner(fill, 4)
	local hit = create("TextButton", {
		Position = UDim2.fromOffset(0, -7), Size = UDim2.new(1, 0, 1, 14),
		BackgroundTransparency = 1, Text = "",
	}, bar)

	local function set(newValue)
		value = math.clamp(math.floor(newValue + 0.5), minimum, maximum)
		fill.Size = UDim2.fromScale((value - minimum) / (maximum - minimum), 1)
		text.Text = name .. ": " .. value .. (unit or "%")
		onChange(value)
	end
	local startX
	local function setFromX(x)
		local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		set(minimum + alpha * (maximum - minimum))
	end
	makeDraggable(hit, function(position)
		startX = position.X
		page.ScrollingEnabled = false
		setFromX(startX)
	end, function(delta)
		setFromX(startX + delta.X)
	end, function()
		page.ScrollingEnabled = true
	end)
	set(initial)
	register("slider:" .. name, function() return value end, set)
	return set
end

---------------------------------------------------------------- Feature hotkeys
local binds, capturing = {}, nil
-- Keys the game or menu already uses: movement, jump, dash and target lock
local RESERVED = { W = true, A = true, S = true, D = true, Q = true, T = true, Space = true, Escape = true, Unknown = true }

local function keyRow(row, name, default, action)
	local bind = { key = default, action = action }
	local b = button({ Text = "", TextSize = 12, BackgroundColor3 = THEME.Panel, Size = UDim2.fromScale(1, 1) }, row)
	function bind.show()
		b.Text = name .. " key: " .. bind.key.Name .. " (click to change)"
	end
	bind.show()
	connect(b.Activated, function()
		local cancel = capturing == bind
		if capturing then capturing.show() end
		capturing = nil
		if not cancel then
			capturing = bind
			b.Text = "Press a key... (click to cancel)"
		end
	end)
	table.insert(binds, bind)
	registerKey("key:" .. name, function() return bind.key end, function(code)
		bind.key = code
		bind.show()
	end)
end

local function onHotkey(input)
	if input.UserInputType ~= Enum.UserInputType.Keyboard or UserInputService:GetFocusedTextBox() then return end
	local code = input.KeyCode
	if capturing then
		if RESERVED[code.Name] or code == menuKey then return end
		for _, other in ipairs(binds) do
			if other ~= capturing and other.key == code then return end
		end
		capturing.key = code
		capturing.show()
		capturing = nil
	elseif code ~= menuKey and not waitingForKey then
		for _, bind in ipairs(binds) do
			if bind.key == code then bind.action() end
		end
	end
end

---------------------------------------------------------------- Menu keybind
local function buildKeybind(addRow)
	heading(addRow(22), "Menu Keybind")
	local keyButton = rowButtons(addRow(), { "" })[1]
	local function show()
		keyButton.Text = "Toggle key: " .. menuKey.Name .. " (click to change)"
	end
	show()
	registerKey("menuKey", function() return menuKey end, function(code)
		menuKey = code
		show()
	end)

	connect(keyButton.Activated, function()
		waitingForKey = not waitingForKey
		if waitingForKey then keyButton.Text = "Press a key... (click to cancel)" else show() end
	end)

	-- Called by the single keyboard connection in build()
	return function(keyCode)
		local taken = RESERVED[keyCode.Name]
		for _, bind in ipairs(binds) do
			if bind.key == keyCode then taken = true end
		end
		if taken then
			notify(keyCode.Name .. " is already in use. Pick another key.", true)
			return
		end
		menuKey = keyCode
		waitingForKey = false
		show()
	end
end

---------------------------------------------------------------- Player movement
local function getHumanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function buildMovement(addRow, page, gui, makeDraggable)
	local targetSpeed, speedOn = 16, false
	local humanoid, originalSpeed, speedConnection, respawnConnection, jumpConnection
	local lastJump = 0
	local flySpeed, flyOn = 50, false
	local flyStep, flyRespawn, flyParts, flyHumanoid

	-- The tiny offset lets us see the game write a whole number that equals our speed.
	-- Without it, a stun ending at that number goes unnoticed and you can stay frozen.
	local OFFSET = 0.001
	local lastApplied, stepConnection

	local function sync()
		if not humanoid or humanoid.Health <= 0 then return end
		local current = humanoid.WalkSpeed
		if lastApplied == nil or math.abs(current - lastApplied) > OFFSET / 2 then
			originalSpeed = current -- the game's latest value, restored when switched off
		end
		local character = humanoid.Parent
		if character and character:GetAttribute(CONFIG.PauseAttribute) == true then
			if lastApplied then
				lastApplied = nil
				humanoid.WalkSpeed = originalSpeed
			end
			return
		end
		lastApplied = targetSpeed + OFFSET
		if math.abs(current - lastApplied) > OFFSET / 2 then humanoid.WalkSpeed = lastApplied end
	end

	local function release()
		if speedConnection then speedConnection:Disconnect(); speedConnection = nil end
		if stepConnection then stepConnection:Disconnect(); stepConnection = nil end
		if humanoid and originalSpeed and lastApplied then
			if math.abs(humanoid.WalkSpeed - lastApplied) <= OFFSET / 2 then humanoid.WalkSpeed = originalSpeed end
		end
		humanoid, originalSpeed, lastApplied = nil, nil, nil
	end

	local function attach(character)
		release()
		local found = character:WaitForChild("Humanoid", 5)
		if not (found and speedOn and player.Character == character) then return end
		release()
		humanoid = found
		speedConnection = found:GetPropertyChangedSignal("WalkSpeed"):Connect(sync)
		-- Runs before physics so abilities and attacks cannot keep another speed
		stepConnection = RunService.Stepped:Connect(sync)
		sync()
	end

	local function setSpeed(enabled)
		speedOn = enabled
		if respawnConnection then respawnConnection:Disconnect(); respawnConnection = nil end
		if enabled then
			respawnConnection = player.CharacterAdded:Connect(attach)
			if player.Character then task.spawn(attach, player.Character) end
		else
			release()
		end
	end

	local function setInfiniteJump(enabled)
		if jumpConnection then jumpConnection:Disconnect(); jumpConnection = nil end
		if not enabled then return end
		-- JumpRequest covers keyboard, controller and the mobile jump button
		jumpConnection = UserInputService.JumpRequest:Connect(function()
			local current = getHumanoid()
			if not flyOn and current and current.Health > 0 and not current.Sit and os.clock() - lastJump > 0.2 then
				lastJump = os.clock()
				current:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end)
	end

	heading(addRow(22), "Player Movement")
	local speedSwitch, speedState = toggleRow(addRow(), "Speed Changer", setSpeed)
	keyRow(addRow(), "Speed", Enum.KeyCode.C, function() speedSwitch(not speedState()) end)
	local speedLabel = label({ Text = "Speed: 16", Size = UDim2.fromScale(1, 1) }, addRow(18))
	local bar = create("Frame", {
		Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 10),
		BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
	}, addRow(26))
	corner(bar, 5)
	local fill = create("Frame", {
		Size = UDim2.fromScale(0.16, 1), BackgroundColor3 = THEME.Pink, BorderSizePixel = 0,
	}, bar)
	corner(fill, 5)
	local hitbox = create("TextButton", {
		Position = UDim2.fromOffset(0, -8), Size = UDim2.new(1, 0, 1, 16),
		BackgroundTransparency = 1, Text = "",
	}, bar)

	local startX
	local function setSpeedValue(value)
		targetSpeed = math.clamp(math.floor(value + 0.5), 0, 100)
		fill.Size = UDim2.fromScale(targetSpeed / 100, 1)
		speedLabel.Text = "Speed: " .. targetSpeed
		if speedOn then sync() end
	end
	register("speed", function() return targetSpeed end, setSpeedValue)
	local function setFromX(x)
		local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		setSpeedValue(alpha * 100)
	end
	makeDraggable(hitbox, function(position)
		startX = position.X
		page.ScrollingEnabled = false
		setFromX(startX)
	end, function(delta)
		setFromX(startX + delta.X)
	end, function()
		page.ScrollingEnabled = true
	end)

	toggleRow(addRow(), "Infinite Jump", setInfiniteJump)

	-- Infinite dash: our own Q dash with no cooldown
	local DASH_SPEED, DASH_TIME = 90, 0.15
	local dashConnection, dashParts

	local function endDash(parts)
		for _, part in ipairs(parts or {}) do part:Destroy() end
	end

	local function dash()
		local humanoid_ = getHumanoid()
		local root = humanoid_ and humanoid_.RootPart
		if flyOn or not root or humanoid_.Health <= 0 then return end -- Q means "down" while flying
		local direction = humanoid_.MoveDirection
		if direction.Magnitude < 0.1 then direction = root.CFrame.LookVector end
		endDash(dashParts)
		local attachment = create("Attachment", {}, root)
		local velocity = create("LinearVelocity", {
			Attachment0 = attachment, MaxForce = 1e6, VectorVelocity = direction.Unit * DASH_SPEED,
		}, root)
		local parts = { velocity, attachment }
		dashParts = parts
		task.delay(DASH_TIME, endDash, parts)
	end

	local function setInfiniteDash(enabled)
		if dashConnection then dashConnection:Disconnect(); dashConnection = nil end
		endDash(dashParts)
		if not enabled then return end
		dashConnection = UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Q and not UserInputService:GetFocusedTextBox() then dash() end
		end)
	end

	toggleRow(addRow(), "Infinite Dash (Q)", setInfiniteDash)

	local function stopFlying()
		if flyStep then flyStep:Disconnect(); flyStep = nil end
		for _, part in ipairs(flyParts or {}) do part:Destroy() end
		flyParts = nil
		if flyHumanoid then
			flyHumanoid.PlatformStand = false
			flyHumanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			flyHumanoid = nil
		end
	end

	local function held(key, padButton)
		if UserInputService:GetFocusedTextBox() then return false end
		return UserInputService:IsKeyDown(key)
			or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, padButton)
	end

	local function startFlying(character)
		stopFlying()
		local root = character:WaitForChild("HumanoidRootPart", 5)
		local found = character:WaitForChild("Humanoid", 5)
		if not (root and found and flyOn and player.Character == character) then return end
		stopFlying()
		flyHumanoid = found
		found.PlatformStand = true

		local attachment = create("Attachment", {}, root)
		local velocity = create("LinearVelocity", {
			Attachment0 = attachment, MaxForce = 1e6, VectorVelocity = Vector3.zero,
		}, root)
		local align = create("AlignOrientation", {
			Attachment0 = attachment, Mode = Enum.OrientationAlignmentMode.OneAttachment,
			MaxTorque = 1e6, Responsiveness = 50, CFrame = root.CFrame.Rotation,
		}, root)
		flyParts = { velocity, align, attachment }

		flyStep = RunService.RenderStepped:Connect(function()
			local camera = workspace.CurrentCamera
			if not camera or found.Health <= 0 then
				velocity.VectorVelocity = Vector3.zero
				return
			end
			local look, right = camera.CFrame.LookVector, camera.CFrame.RightVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = flat.Magnitude > 0.001 and flat.Unit or root.CFrame.LookVector
			-- MoveDirection covers keyboard, thumbstick and mobile; aim the camera to climb or dive
			local move = found.MoveDirection
			local direction = look * move:Dot(flat) + right * move:Dot(right)
			if held(Enum.KeyCode.Space, Enum.KeyCode.ButtonA) then direction += Vector3.yAxis end
			if held(Enum.KeyCode.Q, Enum.KeyCode.ButtonB) then direction -= Vector3.yAxis end
			if direction.Magnitude > 1 then direction = direction.Unit end
			velocity.VectorVelocity = direction * flySpeed
			align.CFrame = CFrame.lookAt(Vector3.zero, flat)
		end)
	end

	local function setFly(enabled)
		flyOn = enabled
		if flyRespawn then flyRespawn:Disconnect(); flyRespawn = nil end
		if enabled then
			flyRespawn = player.CharacterAdded:Connect(startFlying)
			if player.Character then task.spawn(startFlying, player.Character) end
		else
			stopFlying()
		end
	end

	local flySwitch, flyState = toggleRow(addRow(), "Fly", setFly)
	keyRow(addRow(), "Fly", Enum.KeyCode.X, function() flySwitch(not flyState()) end)
	local flyLabel = label({ Text = "Fly speed: 50", Size = UDim2.fromScale(1, 1) }, addRow(18))
	local flyBar = create("Frame", {
		Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 10),
		BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
	}, addRow(26))
	corner(flyBar, 5)
	local flyFill = create("Frame", {
		Size = UDim2.fromScale(50 / 150, 1), BackgroundColor3 = THEME.Pink, BorderSizePixel = 0,
	}, flyBar)
	corner(flyFill, 5)
	local flyHit = create("TextButton", {
		Position = UDim2.fromOffset(0, -8), Size = UDim2.new(1, 0, 1, 16),
		BackgroundTransparency = 1, Text = "",
	}, flyBar)

	local function showFlySpeed(value)
		flySpeed = value
		flyFill.Size = UDim2.fromScale(value / 150, 1)
		flyLabel.Text = "Fly speed: " .. value
	end

	register("flySpeed", function() return flySpeed end, showFlySpeed)

	local flyStartX
	local function setFlyFromX(x)
		local alpha = math.clamp((x - flyBar.AbsolutePosition.X) / math.max(flyBar.AbsoluteSize.X, 1), 0, 1)
		showFlySpeed(math.floor(alpha * 150 + 0.5))
	end
	makeDraggable(flyHit, function(position)
		flyStartX = position.X
		page.ScrollingEnabled = false
		setFlyFromX(flyStartX)
	end, function(delta)
		setFlyFromX(flyStartX + delta.X)
	end, function()
		page.ScrollingEnabled = true
	end)

	-- No Clip: walk through walls
	local clipLoop
	local clipped = setmetatable({}, { __mode = "k" }) -- parts we turned off, to restore later

	local function setNoClip(enabled)
		if clipLoop then clipLoop:Disconnect(); clipLoop = nil end
		if enabled then
			-- Every physics step, because the Humanoid turns collision back on
			clipLoop = RunService.Stepped:Connect(function()
				local character = player.Character
				if not character then return end
				for _, part in ipairs(character:GetDescendants()) do
					if part:IsA("BasePart") and part.CanCollide then
						clipped[part] = true
						part.CanCollide = false
					end
				end
			end)
		else
			for part in pairs(clipped) do part.CanCollide = true end
			table.clear(clipped)
		end
	end

	local clipSwitch, clipState = toggleRow(addRow(), "No Clip", setNoClip)
	keyRow(addRow(), "No Clip", Enum.KeyCode.N, function() clipSwitch(not clipState()) end)

	-- Not tracked in "connections", so the general cleanup can't cancel it first
	gui.Destroying:Connect(function()
		setSpeed(false)
		setInfiniteJump(false)
		setInfiniteDash(false)
		setFly(false)
		setNoClip(false)
	end)
end

---------------------------------------------------------------- ESP
local function buildEsp(addRow, page, gui, makeDraggable)
	local colors = { players = Color3.fromRGB(185, 90, 255), npcs = Color3.fromRGB(255, 165, 45) }
	local show = { players = false, npcs = false, highlight = true, names = true, bones = false }
	local marks, scan, drawing = {}, 0, nil
	local MAX_HIGHLIGHTS = 250 -- Roblox draws 255 at once, so the nearest get priority
	local BONES = {
		-- R15
		{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
		{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
		{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
		{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
		{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
		-- R6
		{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
		{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
	}

	local function clear(model)
		local mark = marks[model]
		if not mark then return end
		mark.highlight:Destroy()
		mark.tag:Destroy()
		for _, line in pairs(mark.lines) do line:Destroy() end
		marks[model] = nil
	end

	local function paint(mark)
		local color = colors[mark.kind]
		mark.highlight.FillColor = color
		mark.highlight.OutlineColor = color
		mark.text.TextColor3 = color
		for _, line in pairs(mark.lines) do line.Color3 = color end
	end

	local function refresh()
		local seen, nearby = {}, {}
		local mine = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		-- Any model with a living Humanoid except you; players and NPCs are switched separately
		for _, object in ipairs(workspace:GetDescendants()) do
			local model = object:IsA("Humanoid") and object.Health > 0 and object.Parent
			local root = model and model ~= player.Character
				and (model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart"))
			local other = root and Players:GetPlayerFromCharacter(model)
			local kind = other and "players" or "npcs"
			if root and show[kind] then
				seen[model] = true
				local mark = marks[model]
				if mark and not (mark.highlight.Parent == model and mark.tag.Parent == root and mark.kind == kind) then
					clear(model)
					mark = nil
				end
				if not mark then
					local tag = create("BillboardGui", {
						Size = UDim2.fromOffset(180, 20), StudsOffset = Vector3.new(0, 2.5, 0), AlwaysOnTop = true,
					}, root)
					mark = {
						kind = kind, tag = tag, lines = {},
						text = label({ Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1) }, tag),
						highlight = create("Highlight", {
							FillTransparency = 0.65, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
						}, model),
					}
					marks[model] = mark
					paint(mark)
				end
				mark.tag.Enabled = show.names
				mark.highlight.Enabled = false
				local distance = mine and math.floor((mine.Position - root.Position).Magnitude) or 0
				mark.text.Text = (other and other.DisplayName or model.Name) .. " [" .. distance .. "]"
				table.insert(nearby, { mark = mark, distance = distance })
			end
		end
		table.sort(nearby, function(a, b) return a.distance < b.distance end)
		for index = 1, math.min(#nearby, MAX_HIGHLIGHTS) do
			nearby[index].mark.highlight.Enabled = show.highlight
		end
		for model in pairs(marks) do
			if not seen[model] then clear(model) end
		end
	end

	local function drawBones()
		for model, mark in pairs(marks) do
			for index, bone in ipairs(BONES) do
				local a, b = model:FindFirstChild(bone[1]), model:FindFirstChild(bone[2])
				local line = mark.lines[index]
				if a and b then
					if not line then
						line = create("LineHandleAdornment", {
							Adornee = workspace.Terrain, AlwaysOnTop = true, ZIndex = 5, Thickness = 3, Color3 = colors[mark.kind],
						}, gui)
						mark.lines[index] = line
					end
					line.CFrame = CFrame.lookAt(a.Position, b.Position)
					line.Length = (b.Position - a.Position).Magnitude
					line.Visible = true
				elseif line then
					line.Visible = false
				end
			end
		end
	end

	local function stop()
		scan += 1
		if drawing then drawing:Disconnect(); drawing = nil end
		for model in pairs(marks) do clear(model) end
	end

	-- Restart with only the features that are switched on
	local function restart()
		stop()
		if not (show.players or show.npcs) then return end
		local mine = scan
		task.spawn(function()
			while scan == mine do
				local ok, err = pcall(refresh)
				if not ok then warn("[FightMenu] ESP: " .. tostring(err)) end
				task.wait(0.5)
			end
		end)
		if show.bones then drawing = RunService.RenderStepped:Connect(drawBones) end
	end

	heading(addRow(22), "ESP")
	local switches = {}
	for _, entry in ipairs({
		{ "Player ESP", "players" }, { "NPC ESP", "npcs" },
		{ "Highlight (through walls)", "highlight" }, { "Names + distance", "names" },
		{ "Bone lines", "bones" },
	}) do
		local set = toggleRow(addRow(), entry[1], function(enabled)
			show[entry[2]] = enabled
			restart()
		end, show[entry[2]])
		switches[entry[2]] = set
	end

	-- One key hides all ESP, then brings back what was on
	local remembered = { players = true, npcs = true }
	keyRow(addRow(), "ESP", Enum.KeyCode.Z, function()
		if show.players or show.npcs then
			remembered = table.clone(show)
			switches.players(false)
			switches.npcs(false)
		else
			switches.players(remembered.players == true)
			switches.npcs(remembered.npcs == true)
		end
	end)

	-- Color picker: players and NPCs each keep their own color
	local editing = "players"
	local choice = rowButtons(addRow(28), { "Edit player color", "Edit NPC color" })
	local preview = label({ Text = "", Size = UDim2.fromScale(1, 1) }, addRow(20))
	preview:SetAttribute("NoTheme", true)
	local sliders = {}

	local function showColor()
		local color = colors[editing]
		local rgb = { math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255) }
		preview.Text = editing == "players" and "Player ESP color" or "NPC ESP color"
		preview.TextColor3 = color
		for index, slider in ipairs(sliders) do
			slider.text.Text = slider.name .. ": " .. rgb[index]
			slider.fill.Size = UDim2.fromScale(rgb[index] / 255, 1)
		end
	end

	for index, name in ipairs({ "Red", "Green", "Blue" }) do
		local text = label({
			Text = "", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 1),
		}, addRow(16))
		local bar = create("Frame", {
			Position = UDim2.fromOffset(8, 7), Size = UDim2.new(1, -16, 0, 8),
			BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
		}, addRow(22))
		local fill = create("Frame", { BorderSizePixel = 0, BackgroundColor3 = THEME.Pink }, bar)
		local hit = create("TextButton", {
			Position = UDim2.fromOffset(0, -7), Size = UDim2.new(1, 0, 1, 14),
			BackgroundTransparency = 1, Text = "",
		}, bar)
		sliders[index] = { name = name, text = text, fill = fill }

		local startX
		local function setFromX(x)
			local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
			local color = colors[editing]
			local rgb = { color.R, color.G, color.B }
			rgb[index] = alpha
			colors[editing] = Color3.new(rgb[1], rgb[2], rgb[3])
			showColor()
			for _, mark in pairs(marks) do paint(mark) end
		end
		makeDraggable(hit, function(position)
			startX = position.X
			page.ScrollingEnabled = false
			setFromX(startX)
		end, function(delta)
			setFromX(startX + delta.X)
		end, function()
			page.ScrollingEnabled = true
		end)
	end

	for _, kind in ipairs({ "players", "npcs" }) do
		register("color:" .. kind, function()
			local color = colors[kind]
			return { color.R, color.G, color.B }
		end, function(value)
			colors[kind] = Color3.new(value[1], value[2], value[3])
			showColor()
			for _, mark in pairs(marks) do paint(mark) end
		end)
	end

	connect(choice[1].Activated, function() editing = "players"; showColor() end)
	connect(choice[2].Activated, function() editing = "npcs"; showColor() end)
	showColor()

	gui.Destroying:Connect(stop)
end

---------------------------------------------------------------- Explorer (expandable, searchable)
local function buildExplorer(addRow)
	local PAGE = 150
	local expanded, limit, query = { workspace = true }, PAGE, ""
	local rows, npcKeys, selected = {}, setmetatable({}, { __mode = "k" }), nil
	local render

	heading(addRow(22), "Explorer")
	local searchRow = addRow(30)
	local search = create("TextBox", {
		Size = UDim2.new(1, -90, 1, 0), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = THEME.Text,
		PlaceholderText = "Search name or class...", PlaceholderColor3 = THEME.Muted,
		Text = "", ClearTextOnFocus = false,
	}, searchRow)
	corner(search)
	local refreshButton = button({
		Text = "Refresh", BackgroundColor3 = THEME.Panel,
		Position = UDim2.new(1, -82, 0, 0), Size = UDim2.new(0, 82, 1, 0),
	}, searchRow)
	local summary = label({
		Text = "Press Refresh to scan", TextSize = 12, TextColor3 = THEME.Muted,
		TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.fromScale(1, 1),
	}, addRow(18))

	local function scroller(height)
		local frame = create("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = THEME.Background, BorderSizePixel = 0,
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
		}, addRow(height))
		corner(frame)
		return frame
	end
	local tree = scroller(180)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, tree)
	local details = label({
		Text = "Select an object to inspect it", TextSize = 12, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -14, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}, scroller(100))

	-- Other players' characters are left out, the same as in the dump
	local function hidden(object)
		for _, other in ipairs(Players:GetPlayers()) do
			local character = other ~= player and other.Character
			if character and (object == character or object:IsDescendantOf(character)) then return true end
		end
		return false
	end

	local instanceNode
	local function childNodes(object)
		local children = object:GetChildren()
		table.sort(children, function(a, b) return a.Name:lower() < b.Name:lower() end)
		local nodes = {}
		for _, child in ipairs(children) do
			if not hidden(child) then table.insert(nodes, instanceNode(child)) end
		end
		return nodes
	end
	function instanceNode(object, key, text)
		return {
			key = key or object, text = text or object.Name, class = object.ClassName, object = object,
			children = #object:GetChildren() > 0 and function() return childNodes(object) end or nil,
		}
	end
	local function group(key, text, class, children)
		return { key = key, text = text, class = class, children = children }
	end

	local function npcNodes()
		local nodes = {}
		for _, object in ipairs(workspace:GetDescendants()) do
			local model = object:IsA("Humanoid") and object.Parent
			if model and model:IsA("Model") and not Players:GetPlayerFromCharacter(model) then
				npcKeys[model] = npcKeys[model] or {}
				local text = string.format("%s (HP %d/%d)", model.Name, object.Health, object.MaxHealth)
				table.insert(nodes, instanceNode(model, npcKeys[model], text))
			end
		end
		return nodes
	end

	local function tools(container, nodes)
		for _, item in ipairs(container and container:GetChildren() or {}) do
			if item:IsA("Tool") then table.insert(nodes, instanceNode(item)) end
		end
		return nodes
	end

	local function playerNodes()
		local nodes = {}
		for _, other in ipairs(Players:GetPlayers()) do
			local id = "player" .. other.UserId
			table.insert(nodes, group(id, other.DisplayName .. " (@" .. other.Name .. ")", "Player", function()
				local result = {
					group(id .. "held", "Equipped", "Group", function() return tools(other.Character, {}) end),
				}
				if other == player then
					table.insert(result, group(id .. "backpack", "Backpack", "Group", function()
						return tools(other:FindFirstChildOfClass("Backpack"), {})
					end))
				else
					table.insert(result, { key = id .. "private", text = "Backpack: not visible to other players", class = "Info" })
				end
				return result
			end))
		end
		return nodes
	end

	local function searchNodes()
		local found, needle = {}, query:lower()
		local function matches(name, class)
			return name:lower():find(needle, 1, true) or class:lower():find(needle, 1, true)
		end
		for _, object in ipairs(workspace:GetDescendants()) do
			if #found > limit then break end
			if matches(object.Name, object.ClassName) and not hidden(object) then
				local node = instanceNode(object)
				node.children = nil
				table.insert(found, node)
			end
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		for _, item in ipairs(backpack and backpack:GetChildren() or {}) do
			if matches(item.Name, item.ClassName) then table.insert(found, instanceNode(item)) end
		end
		return found
	end

	local function describe(node)
		local lines = { "Name: " .. node.text, "Class: " .. node.class }
		local object = node.object
		if object then
			table.insert(lines, "Path: " .. object:GetFullName())
			table.insert(lines, "Children: " .. #object:GetChildren())
			if object:IsA("BasePart") then
				table.insert(lines, "Position: " .. tostring(object.Position))
				table.insert(lines, "Size: " .. tostring(object.Size))
				table.insert(lines, "Anchored: " .. tostring(object.Anchored))
			elseif object:IsA("Humanoid") then
				table.insert(lines, string.format("Health: %d/%d", object.Health, object.MaxHealth))
				table.insert(lines, string.format("WalkSpeed: %.1f", object.WalkSpeed))
			end
			for name, value in pairs(object:GetAttributes()) do
				table.insert(lines, "@" .. name .. " = " .. tostring(value))
			end
		end
		details.Text = table.concat(lines, "\n")
	end

	local function getRow(index)
		local row = rows[index]
		if row then return row end
		row = { button = create("TextButton", {
			Size = UDim2.new(1, -6, 0, 20), BackgroundTransparency = 1, BorderSizePixel = 0,
			Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.Text,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = index,
		}, tree) }
		rows[index] = row
		connect(row.button.Activated, function()
			local node = row.node
			if row.more then
				limit += PAGE
			elseif node then
				selected = node.key
				describe(node)
				if node.children then expanded[node.key] = not expanded[node.key] or nil end
			end
			render()
		end)
		return row
	end

	function render()
		local flat = {}
		local function walk(nodes, depth)
			for _, node in ipairs(nodes) do
				if #flat > limit then return end
				table.insert(flat, { node = node, depth = depth })
				if node.children and expanded[node.key] then walk(node.children(), depth + 1) end
			end
		end
		if query ~= "" then
			walk(searchNodes(), 0)
		else
			walk({
				group("workspace", "Workspace", "Workspace", function() return childNodes(workspace) end),
				group("npcs", "NPC Inventory", "Group", npcNodes),
				group("players", "Player Inventory", "Group", playerNodes),
			}, 0)
		end

		local shown = math.min(#flat, limit)
		local total = #flat > limit and shown + 1 or shown
		for index = 1, total do
			local row, entry = getRow(index), index <= shown and flat[index] or nil
			row.node, row.more = entry and entry.node, entry == nil
			if entry then
				local node = entry.node
				local arrow = node.children and (expanded[node.key] and "▾ " or "▸ ") or "   "
				row.button.Text = string.rep("    ", entry.depth) .. " " .. arrow .. node.text .. "  [" .. node.class .. "]"
				row.button.TextColor3 = node.key == selected and THEME.Pink or THEME.Text
			else
				row.button.Text = "  Show more..."
				row.button.TextColor3 = THEME.Pink
			end
			row.button.Visible = true
		end
		for index = total + 1, #rows do rows[index].button.Visible = false end
		if total == 0 then details.Text = "No matches" end
	end

	connect(refreshButton.Activated, function()
		summary.Text = "Scanning..."
		local objects, parts, models = 0, 0, 0
		for _, object in ipairs(workspace:GetDescendants()) do
			objects += 1
			if object:IsA("BasePart") then parts += 1 elseif object:IsA("Model") then models += 1 end
		end
		summary.Text = string.format("Objects %d | Parts %d | Models %d | Players %d",
			objects, parts, models, #Players:GetPlayers())
		render()
	end)

	local ticket = 0
	connect(search:GetPropertyChangedSignal("Text"), function()
		ticket += 1
		local mine = ticket
		task.delay(0.3, function()
			if mine ~= ticket then return end
			query, limit = search.Text, PAGE
			render()
		end)
	end)

end

---------------------------------------------------------------- Game dumper
local function buildDumper(addRow, gui)
	local SERVICES = { "Workspace", "ReplicatedStorage", "ReplicatedFirst", "Lighting",
		"StarterGui", "StarterPack", "StarterPlayer", "SoundService", "Teams" }
	local CATEGORIES = { "Hierarchy", "Scripts", "Remotes", "Properties" }
	local PROPERTIES = {
		BasePart = { "Size", "Position", "Anchored", "Transparency", "CanCollide" },
		Humanoid = { "Health", "MaxHealth", "WalkSpeed", "JumpPower" },
		ValueBase = { "Value" }, Animation = { "AnimationId" }, Sound = { "SoundId", "Volume" },
		GuiObject = { "Visible", "Size", "Position" }, Tool = { "ToolTip", "CanBeDropped" },
	}
	local PER_PAGE, LIMIT = 100, 10000
	local results, category, pageIndex, run, running = {}, "Hierarchy", 1, 0, false

	heading(addRow(22), "Game Dumper")
	local status = label({ Text = "Ready", TextSize = 13, Size = UDim2.fromScale(1, 1) }, addRow(20))
	local bar = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0 }, addRow(8))
	local fill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = THEME.Pink, BorderSizePixel = 0 }, bar)
	local controls = rowButtons(addRow(), { "Start Dump", "Stop Dump" })
	local tabs = rowButtons(addRow(28), CATEGORIES)
	local paging = rowButtons(addRow(26), { "< Previous", "Next >" })
	local view = create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = THEME.Background, BorderSizePixel = 0,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
	}, addRow(160))
	local output = create("TextBox", {
		Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		TextColor3 = THEME.Text, Font = Enum.Font.Code, TextSize = 12, Text = "",
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true, MultiLine = true, TextEditable = false, ClearTextOnFocus = false,
	}, view)

	local function render()
		local lines = results[category] or {}
		local pages = math.max(1, math.ceil(#lines / PER_PAGE))
		pageIndex = math.clamp(pageIndex, 1, pages)
		local first = (pageIndex - 1) * PER_PAGE + 1
		output.Text = string.format("%s: %d entries, page %d of %d\n", category, #lines, pageIndex, pages)
			.. table.concat(lines, "\n", first, math.min(first + PER_PAGE - 1, #lines))
		view.CanvasPosition = Vector2.zero
	end

	local function add(name, line)
		if #line > 200 then
			line = string.sub(line, 1, 200)
			while #line > 0 and not utf8.len(line) do line = string.sub(line, 1, -2) end
		end
		table.insert(results[name], line)
	end

	local function inspect(object)
		local line = object:GetFullName() .. " (" .. object.ClassName .. ")"
		add("Hierarchy", line)
		if object:IsA("LuaSourceContainer") then add("Scripts", line) end
		if object:IsA("RemoteEvent") or object:IsA("RemoteFunction") or object:IsA("UnreliableRemoteEvent") then
			add("Remotes", line)
		end
		local found = {}
		for class, names in pairs(PROPERTIES) do
			if object:IsA(class) then
				for _, property in ipairs(names) do
					local ok, value = pcall(function() return object[property] end)
					if ok then table.insert(found, property .. "=" .. tostring(value)) end
				end
			end
		end
		for key, value in pairs(object:GetAttributes()) do
			table.insert(found, "@" .. key .. "=" .. tostring(value))
		end
		if #found > 0 then add("Properties", line .. " " .. table.concat(found, "; ")) end
	end

	-- Other players' characters are left out of the dump
	local function isOtherPlayers(object)
		for _, other in ipairs(Players:GetPlayers()) do
			local character = other ~= player and other.Character
			if character and (object == character or object:IsDescendantOf(character)) then return true end
		end
		return false
	end

	local function dump(mine)
		for _, name in ipairs(CATEGORIES) do results[name] = {} end
		local count, errors = 0, 0
		for index, serviceName in ipairs(SERVICES) do
			local ok, objects = pcall(function() return game:GetService(serviceName):GetDescendants() end)
			for i, object in ipairs(ok and objects or {}) do
				if run ~= mine or count >= LIMIT then break end
				if not isOtherPlayers(object) then
					count += 1
					if not pcall(inspect, object) then errors += 1 end
				end
				if i % 200 == 0 then
					fill.Size = UDim2.fromScale((index - 1 + i / #objects) / #SERVICES, 1)
					status.Text = "Scanning " .. serviceName .. ": " .. count
					task.wait()
				end
			end
			if run ~= mine or count >= LIMIT then break end
			fill.Size = UDim2.fromScale(index / #SERVICES, 1)
		end
		local state = run ~= mine and "Stopped" or count >= LIMIT and "Limit reached" or "Complete"
		status.Text = string.format("%s: %d objects, %d errors", state, count, errors)
		pageIndex = 1
		render()
	end

	connect(controls[1].Activated, function()
		if running then return end
		running = true
		run += 1
		local ok, err = pcall(dump, run)
		running = false
		if not ok then
			status.Text = "Dump failed (see Output)"
			warn("[FightMenu] Dumper: " .. tostring(err))
		end
	end)
	connect(controls[2].Activated, function() run += 1 end)
	for i, name in ipairs(CATEGORIES) do
		connect(tabs[i].Activated, function() category, pageIndex = name, 1; render() end)
	end
	connect(paging[1].Activated, function() pageIndex -= 1; render() end)
	connect(paging[2].Activated, function() pageIndex += 1; render() end)
	gui.Destroying:Connect(function() run += 1 end)
end

---------------------------------------------------------------- Menu themes
local function buildThemes(addRow, gui)
	local ROLES = { "Background", "Sidebar", "Panel", "Accent", "Pink", "Muted" }
	local rgb = Color3.fromRGB
	-- Order in each list matches ROLES ("Pink" is the heading and slider color)
	local THEMES = {
		{ "Default", { rgb(16,13,22), rgb(24,18,34), rgb(32,24,46), rgb(150,80,255), rgb(195,135,255), rgb(160,148,180) } },
		{ "Black", { rgb(0,0,0), rgb(12,12,12), rgb(30,30,30), rgb(90,90,90), rgb(220,220,220), rgb(165,165,165) } },
		{ "Purple", { rgb(40,15,65), rgb(55,22,88), rgb(80,35,125), rgb(155,75,235), rgb(215,165,255), rgb(200,180,220) } },
		{ "Red", { rgb(45,8,12), rgb(65,12,18), rgb(100,22,30), rgb(210,40,55), rgb(255,135,135), rgb(225,185,185) } },
		{ "Green", { rgb(8,35,18), rgb(12,52,28), rgb(20,80,42), rgb(30,145,75), rgb(120,255,165), rgb(180,215,190) } },
		{ "Blue", { rgb(8,20,45), rgb(12,30,68), rgb(22,50,105), rgb(40,110,225), rgb(125,195,255), rgb(180,200,230) } },
		{ "Grey", { rgb(55,55,60), rgb(68,68,74), rgb(90,90,98), rgb(135,135,148), rgb(235,235,245), rgb(205,205,212) } },
		{ "Black + Purple", { rgb(0,0,0), rgb(10,10,10), rgb(85,35,150), rgb(160,85,255), rgb(195,140,255), rgb(215,200,235) } },
	}

	local current, intensity = THEMES[1][2], 1

	local function apply(colors)
		local previous = {}
		for i, role in ipairs(ROLES) do
			previous[i] = THEME[role]
			THEME[role] = colors[i]
		end
		local function swap(object, property)
			for i, old in ipairs(previous) do
				if object[property] == old then
					object[property] = colors[i]
					return
				end
			end
		end
		for _, object in ipairs(gui:GetDescendants()) do
			if not object:GetAttribute("NoTheme") then
				if object:IsA("GuiObject") then swap(object, "BackgroundColor3") end
				if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
					swap(object, "TextColor3")
				end
				if object:IsA("UIStroke") then swap(object, "Color") end
			end
		end
	end

	-- Intensity fades the two accent colors toward grey
	local function refreshColors()
		local function fade(color, grey)
			local mixed = grey:Lerp(color, intensity)
			return rgb(math.round(mixed.R * 255), math.round(mixed.G * 255), math.round(mixed.B * 255))
		end
		local colors = table.clone(current)
		colors[4] = fade(current[4], rgb(95, 95, 101))
		colors[5] = fade(current[5], rgb(176, 176, 183))
		apply(colors)
	end

	heading(addRow(22), "Menu Color")
	local row
	for index, entry in ipairs(THEMES) do
		local column = (index - 1) % 4
		if column == 0 then row = addRow(30) end
		local choice = button({
			Text = entry[1], TextSize = 12, BackgroundColor3 = entry[2][3], TextColor3 = Color3.new(1, 1, 1),
			Position = UDim2.new(column / 4, 2, 0, 0), Size = UDim2.new(1 / 4, -4, 1, 0),
		}, row)
		choice:SetAttribute("NoTheme", true) -- each button keeps its own preview color
		connect(choice.Activated, function()
			current = entry[2]
			refreshColors()
		end)
	end

	register("theme", function()
		for _, entry in ipairs(THEMES) do
			if entry[2] == current then return entry[1] end
		end
		return "Default"
	end, function(name)
		for _, entry in ipairs(THEMES) do
			if entry[1] == name then
				current = entry[2]
				refreshColors()
			end
		end
	end)

	return {
		setIntensity = function(percent)
			intensity = percent / 100
			refreshColors()
		end,
		reset = function()
			current = THEMES[1][2]
			refreshColors()
		end,
	}
end

---------------------------------------------------------------- Configs
local function buildConfigs(addRow)
	local configs, selected, confirmDelete = {}, nil, 0
	local remote

	heading(addRow(22), "Configs")
	local nameBox = create("TextBox", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = THEME.Text,
		PlaceholderText = "Config name...", PlaceholderColor3 = THEME.Muted,
		Text = "", ClearTextOnFocus = false,
	}, addRow(30))
	corner(nameBox)
	local top = rowButtons(addRow(), { "Make New", "Save" })
	local bottom = rowButtons(addRow(), { "Load", "Delete" })
	local list = create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = THEME.Background, BorderSizePixel = 0,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
	}, addRow(100))
	corner(list)
	create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.Name }, list)

	local entries = {}
	local function render()
		for _, entry in ipairs(entries) do entry:Destroy() end
		entries = {}
		for name in pairs(configs) do
			local entry = button({
				Name = name, Text = name, TextSize = 13, Size = UDim2.new(1, -8, 0, 26),
				BackgroundColor3 = name == selected and THEME.Accent or THEME.Panel,
			}, list)
			entry.Activated:Connect(function()
				selected, nameBox.Text = name, name
				render()
			end)
			table.insert(entries, entry)
		end
	end

	local function typedName()
		local name = string.sub(string.match(nameBox.Text, "^%s*(.-)%s*$"), 1, 24)
		if name == "" then notify("Type a config name first.", true) return nil end
		return name
	end

	-- Sends a change to the server; without it the config lasts until you leave
	local function send(action, name, data)
		task.spawn(function()
			local ok, saved, message = false, false, "FightMenuConfigs is not installed"
			if remote then ok, saved, message = pcall(remote.InvokeServer, remote, action, name, data) end
			if not (ok and saved) then
				notify("Kept for this session only: " .. tostring(ok and message or "server error"), true)
			end
		end)
	end

	local function save(name)
		configs[name] = snapshot()
		selected = name
		render()
		notify("Saved '" .. name .. "'")
		send("save", name, configs[name])
	end

	connect(top[1].Activated, function()
		local name = typedName()
		if not name then return end
		if configs[name] then notify("'" .. name .. "' already exists.", true) return end
		applyConfig({}) -- a new config starts from the default settings
		save(name)
	end)
	connect(top[2].Activated, function()
		local name = typedName()
		if name then save(name) end
	end)
	connect(bottom[1].Activated, function()
		local name = typedName()
		if not name then return end
		if not configs[name] then notify("No config called '" .. name .. "'.", true) return end
		applyConfig(configs[name])
		selected = name
		render()
		notify("Loaded '" .. name .. "'")
	end)
	connect(bottom[2].Activated, function()
		local name = typedName()
		if not name then return end
		if not configs[name] then notify("No config called '" .. name .. "'.", true) return end
		if os.clock() - confirmDelete > 4 or selected ~= name then
			confirmDelete, selected = os.clock(), name
			render()
			notify("Press Delete again to remove '" .. name .. "'", true)
			return
		end
		configs[name], selected, confirmDelete = nil, nil, 0
		nameBox.Text = ""
		render()
		notify("Deleted '" .. name .. "'")
		send("delete", name)
	end)

	-- Fetch configs saved in earlier visits
	task.spawn(function()
		remote = ReplicatedStorage:WaitForChild("FightMenuConfigRemote", 10)
		if not remote then return end
		local ok, loaded, stored = pcall(remote.InvokeServer, remote, "list")
		if ok and loaded then
			for name, data in pairs(stored) do
				if configs[name] == nil then configs[name] = data end
			end
			render()
		end
	end)
end

---------------------------------------------------------------- Settings: character, interface, performance
local function buildSettings(addRow, page, gui, makeDraggable, window, ui)
	heading(addRow(22), "Character")
	connect(rowButtons(addRow(), { "Refresh character" })[1].Activated, function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then humanoid.Health = 0 end
	end)

	heading(addRow(22), "Interface")
	local setVisible = toggleRow(addRow(), "Menu Visible", function(value)
		window.Visible = value
		if not value then notify("Reopen with the MENU button or " .. menuKey.Name) end
	end, true)
	connect(window:GetPropertyChangedSignal("Visible"), function()
		setVisible(window.Visible)
	end)
	toggleRow(addRow(), "Animations", function(value) animationsOn = value end, true)
	toggleRow(addRow(), "Notifications", function(value) notificationsOn = value end, true)
	local setTransparency = sliderRow(addRow, page, makeDraggable, "Transparency", 0, 60, 0, ui.setTransparency)
	local setIntensity = sliderRow(addRow, page, makeDraggable, "Accent intensity", 30, 100, 100, function(value)
		if ui.themes then ui.themes.setIntensity(value) end
	end)
	connect(rowButtons(addRow(), { "Reset GUI Layout" })[1].Activated, function()
		ui.resetLayout()
		setTransparency(0)
		setIntensity(100)
		if ui.themes then ui.themes.reset() end
	end)

	heading(addRow(22), "Performance")
	local performance = label({ Text = "Measuring...", TextSize = 13, Size = UDim2.fromScale(1, 1) }, addRow(34))
	local frames, since = 0, os.clock()
	connect(RunService.Heartbeat, function()
		frames += 1
		local now = os.clock()
		if now - since < 1 then return end
		performance.Text = string.format("FPS %d | Ping %d ms | Memory %d MB\nInstances %d | Players %d",
			math.round(frames / (now - since)), math.round(player:GetNetworkPing() * 1000),
			math.round(Stats:GetTotalMemoryUsageMb()), Stats.InstanceCount, #Players:GetPlayers())
		frames, since = 0, now
	end)
end

---------------------------------------------------------------- Combat: target lock, counter, info
local function buildCombat(addRow, gui, page, makeDraggable)
	local RANGE, COMBO_WINDOW, KEY = 100, 2, Enum.KeyCode.T
	local enabled = false
	local target, targetRoot, healthConnection, turned, loop, lastHealth
	local marker -- declared here so unlock() can remove it
	local hits, damage, combo, best, lastHit = 0, 0, 0, 0, 0
	-- Knockback follow
	local KNOCKBACK, BEHIND, WATCH, DELAY = 12, 4, 1, 0.25
	local HIT_RANGE = 15 -- without a lock, damage to anyone this close counts as your hit
	local followLoop, watched, nextScan = nil, {}, 0

	-- Your move scripts can read this to aim: player:FindFirstChild("LockTarget")
	local old = player:FindFirstChild("LockTarget")
	if old then old:Destroy() end
	local shared = create("ObjectValue", { Name = "LockTarget" }, player)

	heading(addRow(22), "Target Lock")
	local nameText, healthText, fill, counter

	local function showCounter()
		counter.Text = string.format("Hits: %d   Damage: %d   Combo: %d   Best: %d",
			hits, math.floor(damage + 0.5), combo, best)
	end

	local function onHealth(health)
		if lastHealth and health < lastHealth then
			damage = damage + (lastHealth - health)
			hits = hits + 1
			combo = os.clock() - lastHit <= COMBO_WINDOW and combo + 1 or 1
			best = math.max(best, combo)
			lastHit = os.clock()
			showCounter()
		end
		lastHealth = health
	end

	local function restoreTurning()
		if turned then turned.AutoRotate = true; turned = nil end
	end

	local function unlock()
		if target then onHealth(target.Health) end -- count the final blow
		if healthConnection then healthConnection:Disconnect(); healthConnection = nil end
		if marker then marker:Destroy(); marker = nil end
		target, targetRoot, lastHealth, shared.Value = nil, nil, nil, nil
		restoreTurning()
		nameText.Text = "No target"
		healthText.Text = ""
		fill.Size = UDim2.fromScale(0, 1)
	end

	-- All living enemies and dummies in range, nearest first
	local function findEnemies(position)
		local found = {}
		for _, object in ipairs(workspace:GetDescendants()) do
			if object:IsA("Humanoid") and object.Health > 0 and object.Parent ~= player.Character and object.RootPart then
				local away = (object.RootPart.Position - position).Magnitude
				if away <= RANGE then table.insert(found, { humanoid = object, away = away }) end
			end
		end
		table.sort(found, function(a, b) return a.away < b.away end)
		return found
	end

	local function lock(switching)
		local mine = getHumanoid()
		if not (mine and mine.RootPart) then return end
		local enemies = findEnemies(mine.RootPart.Position)
		local index = 1
		if switching then
			for i, entry in ipairs(enemies) do
				if entry.humanoid == target then index = i % #enemies + 1 end
			end
		end
		local found = enemies[index] and enemies[index].humanoid
		if found and found == target then return end
		if target then unlock() end
		if not found then
			nameText.Text = "No enemy or dummy in range"
			return
		end
		target, targetRoot, lastHealth = found, found.RootPart, found.Health
		shared.Value = targetRoot
		healthConnection = found.HealthChanged:Connect(onHealth)
		marker = create("BillboardGui", {
			Adornee = targetRoot, Size = UDim2.fromOffset(100, 36), AlwaysOnTop = true,
			StudsOffsetWorldSpace = Vector3.new(0, 5, 0),
		}, gui)
		label({
			Text = "▼ LOCKED", Font = Enum.Font.GothamBold, TextSize = 16,
			TextColor3 = Color3.fromRGB(255, 220, 60), Size = UDim2.fromScale(1, 1),
		}, marker)
	end

	local function teleportBehind(root, enemyRoot)
		local facing = enemyRoot.CFrame.LookVector * Vector3.new(1, 0, 1)
		if facing.Magnitude < 0.1 then facing = (enemyRoot.Position - root.Position) * Vector3.new(-1, 0, -1) end
		if facing.Magnitude < 0.1 then return end
		local offset = -facing.Unit * BEHIND

		-- Stop short of walls instead of teleporting inside them
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character, enemyRoot.Parent }
		local wall = workspace:Raycast(enemyRoot.Position, offset, params)
		local position = enemyRoot.Position + offset
		if wall then position = wall.Position + wall.Normal * 1.5 end

		local face = Vector3.new(enemyRoot.Position.X, position.Y, enemyRoot.Position.Z)
		if (face - position).Magnitude < 0.1 then return end
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(position, face)
	end

	-- Watches nearby enemies for a hit followed by knockback; works with or without a lock
	local function followStep()
		local mine = getHumanoid()
		local root = mine and mine.RootPart
		if not root or mine.Health <= 0 then
			table.clear(watched)
			return
		end
		local now = os.clock()
		if now >= nextScan then
			nextScan = now + 0.5
			for _, entry in ipairs(findEnemies(root.Position)) do
				local humanoid = entry.humanoid
				if not watched[humanoid] then
					local position = humanoid.RootPart.Position
					watched[humanoid] = {
						health = humanoid.Health, old = position, new = position, sampled = now,
					}
				end
			end
		end

		for humanoid, state in pairs(watched) do
			local enemyRoot = humanoid.RootPart
			if not enemyRoot or not humanoid:IsDescendantOf(workspace) or humanoid.Health <= 0 then
				watched[humanoid] = nil
				continue
			end
			if now - state.sampled >= 0.2 then
				state.old, state.new, state.sampled = state.new, enemyRoot.Position, now
			end
			local hurt = humanoid.Health < state.health
			state.health = humanoid.Health
			-- While locked on, only the locked target is followed
			if target and humanoid ~= target then
				state.origin = nil
				continue
			end
			if hurt and (humanoid == target or (state.old - root.Position).Magnitude <= HIT_RANGE) then
				state.origin, state.hitTime, state.farSince = state.old, now, nil
			end
			if not state.origin then continue end
			if not state.farSince then
				if now - state.hitTime > WATCH then
					state.origin = nil
				elseif (enemyRoot.Position - state.origin).Magnitude >= KNOCKBACK then
					state.farSince = now
				end
			elseif now - state.farSince >= DELAY then
				teleportBehind(root, enemyRoot)
				-- One teleport at a time, even if an attack launched several enemies
				for _, other in pairs(watched) do other.origin = nil end
				break
			end
		end
	end

	local function step()
		if combo > 0 and os.clock() - lastHit > COMBO_WINDOW then
			combo = 0
			showCounter()
		end
		if not target then return end
		local mine = getHumanoid()
		local root = mine and mine.RootPart
		if not root or mine.Health <= 0 or target.Health <= 0 or not targetRoot:IsDescendantOf(workspace)
			or (targetRoot.Position - root.Position).Magnitude > RANGE then
			unlock()
			return
		end

		local away = (targetRoot.Position - root.Position).Magnitude
		local model = target.Parent
		local other = Players:GetPlayerFromCharacter(model)
		nameText.Text = string.format("%s  [%d studs]", other and other.DisplayName or model.Name, away)
		healthText.Text = string.format("Health: %d / %d", target.Health, target.MaxHealth)
		fill.Size = UDim2.fromScale(math.clamp(target.Health / math.max(target.MaxHealth, 1), 0, 1), 1)

		-- Turn your character (not the camera) so moves fired forward go at the target
		local look = Vector3.new(targetRoot.Position.X, root.Position.Y, targetRoot.Position.Z)
		if mine.PlatformStand or mine.Sit or (look - root.Position).Magnitude < 0.1 then
			restoreTurning()
			return
		end
		mine.AutoRotate = false
		turned = mine
		root.CFrame = CFrame.lookAt(root.Position, look)
	end

	toggleRow(addRow(), "Target Lock (T)", function(value)
		enabled = value
		if loop then loop:Disconnect(); loop = nil end
		if value then
			loop = RunService.Heartbeat:Connect(step)
			nameText.Text = "Press T to lock on"
		else
			unlock()
		end
	end)

	local setFollow, isFollowing = toggleRow(addRow(), "Follow Knockback", function(value)
		if followLoop then followLoop:Disconnect(); followLoop = nil end
		table.clear(watched)
		nextScan = 0
		if value then followLoop = RunService.Heartbeat:Connect(followStep) end
	end)
	keyRow(addRow(), "Follow Knockback", Enum.KeyCode.G, function() setFollow(not isFollowing()) end)

	keyRow(addRow(), "Switch Target", Enum.KeyCode.V, function()
		if enabled then lock(true) end
	end)

	nameText = label({ Text = "No target", Size = UDim2.fromScale(1, 1) }, addRow(20))
	local bar = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0 }, addRow(10))
	fill = create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = THEME.Pink, BorderSizePixel = 0 }, bar)
	healthText = label({ Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1) }, addRow(18))

	-- Teleport behind a player you pick
	heading(addRow(22), "Teleport To Player")
	local chosen = nil
	local playerList = create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = THEME.Background, BorderSizePixel = 0,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
	}, addRow(110))
	corner(playerList)
	create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.Name }, playerList)

	local function teleportTo(other)
		if not other or other.Parent ~= Players then
			notify("Pick a player from the list first.", true)
			return
		end
		local mine = getHumanoid()
		local root = mine and mine.RootPart
		local enemy = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if not root or mine.Health <= 0 then return end
		if not enemy then
			-- With StreamingEnabled, far away characters may not be loaded on your screen
			notify(other.DisplayName .. " is not loaded yet. Try again closer.", true)
			return
		end
		teleportBehind(root, enemy)
	end

	local entries = {}
	local function listPlayers(leaving)
		for _, entry in ipairs(entries) do entry:Destroy() end
		entries = {}
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other ~= leaving then
				local entry = button({
					Name = other.Name, Text = other.DisplayName .. " (@" .. other.Name .. ")", TextSize = 13,
					Size = UDim2.new(1, -8, 0, 28),
					BackgroundColor3 = other == chosen and THEME.Accent or THEME.Panel,
				}, playerList)
				entry.Activated:Connect(function()
					chosen = other
					teleportTo(other)
					listPlayers()
				end)
				table.insert(entries, entry)
			end
		end
	end
	listPlayers()
	connect(Players.PlayerAdded, function() listPlayers() end)
	connect(Players.PlayerRemoving, function(other)
		if other == chosen then chosen = nil end
		listPlayers(other)
	end)
	keyRow(addRow(), "TP to selected", Enum.KeyCode.H, function() teleportTo(chosen) end)

	-- Fight Aura: auto punch other players (never NPCs) who come close
	heading(addRow(22), "Fight Aura")
	local PUNCH_DELAY = 0.35
	local auraRange, auraLoop, auraTurned, lastPunch = 8, nil, nil, 0

	-- Your punch script listens to this: player.FightAuraAttack.Event
	local oldAttack = player:FindFirstChild("FightAuraAttack")
	if oldAttack then oldAttack:Destroy() end
	local attack = create("BindableEvent", { Name = "FightAuraAttack" }, player)

	local function stopFacing()
		if auraTurned then auraTurned.AutoRotate = true; auraTurned = nil end
	end

	local auraStatus -- tells you why it is or is not punching
	local function say(text)
		if auraStatus then auraStatus.Text = text end
	end

	-- Why the closest other player is not being punched
	local function explain(position)
		local text, closest = "No other players in the server", math.huge
		for _, other in ipairs(Players:GetPlayers()) do
			local character = other ~= player and other.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 and humanoid.RootPart then
				local away = (humanoid.RootPart.Position - position).Magnitude
				if away < closest then
					closest = away
					if player.Team ~= nil and other.Team == player.Team then
						text = other.DisplayName .. " is on your team"
					elseif character:FindFirstChildOfClass("ForceField") then
						text = other.DisplayName .. " has spawn protection"
					else
						text = string.format("%s is %d studs away (range %d)", other.DisplayName, math.floor(away), auraRange)
					end
				end
			end
		end
		return text
	end

	local function nearestPlayer(position)
		local best, bestAway = nil, auraRange
		for _, other in ipairs(Players:GetPlayers()) do
			local character = other ~= player and other.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local teammate = player.Team ~= nil and other.Team == player.Team
			if humanoid and humanoid.Health > 0 and humanoid.RootPart and not teammate
				and not character:FindFirstChildOfClass("ForceField") then -- skip spawn protection
				local away = (humanoid.RootPart.Position - position).Magnitude
				if away <= bestAway then best, bestAway = humanoid, away end
			end
		end
		return best
	end

	local function auraStep()
		local mine = getHumanoid()
		local root = mine and mine.RootPart
		if not root or mine.Health <= 0 or mine.Sit or mine.PlatformStand
			or player.Character:GetAttribute(CONFIG.PauseAttribute) == true then
			stopFacing()
			say("Paused: flying, sitting, stunned or respawning")
			return
		end
		-- A locked player takes priority over whoever is closest
		local enemy = nearestPlayer(root.Position)
		if target and Players:GetPlayerFromCharacter(target.Parent)
			and (targetRoot.Position - root.Position).Magnitude <= auraRange then
			enemy = target
		end
		if not enemy then
			stopFacing()
			say(explain(root.Position))
			return
		end

		local position = enemy.RootPart.Position
		local look = Vector3.new(position.X, root.Position.Y, position.Z)
		if (look - root.Position).Magnitude >= 0.1 then
			mine.AutoRotate = false
			auraTurned = mine
			root.CFrame = CFrame.lookAt(root.Position, look)
		end

		if os.clock() - lastPunch < PUNCH_DELAY then return end
		lastPunch = os.clock()
		local animator = mine:FindFirstChildOfClass("Animator")
		if animator then
			-- Your own animation if set, otherwise Roblox's standard arm swing
			local id = CONFIG.PunchAnimation
			if id == "" then
				id = mine.RigType == Enum.HumanoidRigType.R6 and "rbxassetid://129967390" or "rbxassetid://522635514"
			end
			pcall(function()
				local track = animator:LoadAnimation(create("Animation", { AnimationId = id }, nil))
				track.Priority = Enum.AnimationPriority.Action
				track:Play()
			end)
		end
		-- An equipped weapon attacks itself; bare hands use FightMenuPunch on the server
		local tool = player.Character:FindFirstChildOfClass("Tool")
		local who = enemy.Parent.Name
		if tool then
			tool:Activate()
			say("Using tool '" .. tool.Name .. "' on " .. who)
		else
			local punch = ReplicatedStorage:FindFirstChild("FightMenuPunch")
			if punch then
				punch:FireServer(enemy.Parent)
				say("Punching " .. who)
			else
				say("No damage: add FightMenuPunch to ServerScriptService")
			end
		end
		attack:Fire(enemy.Parent)
	end

	local auraSwitch, auraState = toggleRow(addRow(), "Fight Aura", function(value)
		if auraLoop then auraLoop:Disconnect(); auraLoop = nil end
		stopFacing()
		say(value and "Looking for players..." or "Off")
		if value then auraLoop = RunService.Heartbeat:Connect(auraStep) end
	end)
	keyRow(addRow(), "Fight Aura", Enum.KeyCode.B, function() auraSwitch(not auraState()) end)
	sliderRow(addRow, page, makeDraggable, "Aura range", 5, 10, 8, function(value) auraRange = value end, " studs")
	auraStatus = label({ Text = "Off", TextSize = 12, TextWrapped = true, Size = UDim2.fromScale(1, 1) }, addRow(30))

	gui.Destroying:Connect(function()
		if auraLoop then auraLoop:Disconnect() end
		stopFacing()
		attack:Destroy()
	end)

	-- OP combat
	do
		local EVADE_RANGE, KNOCK_TIME = 10, 0.8
		local stick, orbit, noKnock, evade = false, false, false, false
		local radius, angle = 8, 0
		local lastHealth, hurtUntil, watchedHumanoid = 0, 0, nil
		local enemies, nextScan, lastEvade = {}, 0, 0
		local seen = setmetatable({}, { __mode = "k" })

		-- Ragdoll and tripping are switched off while No Knockback is on
		local function setSturdy(humanoid, value)
			if not humanoid then return end
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, not value)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not value)
		end

		local function stopKnockback(mine, root)
			if mine ~= watchedHumanoid then
				watchedHumanoid, lastHealth = mine, mine.Health
				setSturdy(mine, true)
			end
			if mine.Health < lastHealth then hurtUntil = os.clock() + KNOCK_TIME end
			lastHealth = mine.Health
			if os.clock() > hurtUntil or mine.PlatformStand then return end
			local walk = mine.MoveDirection * mine.WalkSpeed
			local up = math.min(root.AssemblyLinearVelocity.Y, 0)
			root.AssemblyLinearVelocity = Vector3.new(walk.X, up, walk.Z)
			for _, child in ipairs(root:GetChildren()) do
				if child:IsA("BodyVelocity") or child:IsA("BodyForce")
					or child:IsA("LinearVelocity") or child:IsA("VectorForce") then
					child:Destroy()
				end
			end
		end

		-- Blink behind an enemy who starts an attack animation while facing you
		local function tryEvade(root)
			local now = os.clock()
			if now >= nextScan then
				nextScan, enemies = now + 0.25, findEnemies(root.Position)
			end
			for _, entry in ipairs(enemies) do
				local enemy = entry.humanoid
				local enemyRoot = enemy.RootPart
				local animator = enemy:FindFirstChildOfClass("Animator")
				local toMe = enemyRoot and root.Position - enemyRoot.Position
				if animator and toMe and toMe.Magnitude <= EVADE_RANGE and toMe.Magnitude > 0.1
					and enemyRoot.CFrame.LookVector:Dot(toMe.Unit) > 0.3 then
					for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
						local priority = track.Priority
						local attacking = not track.Looped and track.TimePosition < 0.3
							and priority ~= Enum.AnimationPriority.Core
							and priority ~= Enum.AnimationPriority.Idle
							and priority ~= Enum.AnimationPriority.Movement
						if attacking and now - lastEvade > 0.8 and now - (seen[track] or 0) > 1 then
							seen[track], lastEvade = now, now
							teleportBehind(root, enemyRoot)
							return
						end
					end
				end
			end
		end

		local function opStep(delta)
			local mine = getHumanoid()
			local root = mine and mine.RootPart
			if not root or mine.Health <= 0 or mine.Sit then return end
			if noKnock then stopKnockback(mine, root) end
			if evade then tryEvade(root) end
			if not target or not (stick or orbit) then return end

			local position
			if orbit then
				angle += delta * 8
				position = targetRoot.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
			else
				position = (targetRoot.CFrame * CFrame.new(0, 0, 3)).Position
			end
			local face = Vector3.new(targetRoot.Position.X, position.Y, targetRoot.Position.Z)
			if (face - position).Magnitude < 0.1 then return end
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.lookAt(position, face)
		end

		local loopOp
		local function update()
			local needed = stick or orbit or noKnock or evade
			if needed and not loopOp then
				loopOp = RunService.Heartbeat:Connect(opStep)
			elseif not needed and loopOp then
				loopOp:Disconnect()
				loopOp = nil
			end
		end

		local function remind()
			if not target then notify("Turn on Target Lock and press T to pick a target.", true) end
		end

		heading(addRow(22), "OP Combat")
		local setStick, setOrbit
		setStick = toggleRow(addRow(), "Stick To Target", function(value)
			stick = value
			if value then setOrbit(false); remind() end
			update()
		end)
		setOrbit = toggleRow(addRow(), "Speed Orbit", function(value)
			orbit = value
			if value then setStick(false); remind() end
			update()
		end)
		sliderRow(addRow, page, makeDraggable, "Orbit distance", 4, 20, 8, function(value) radius = value end, " studs")
		toggleRow(addRow(), "No Knockback", function(value)
			noKnock = value
			if not value then
				setSturdy(watchedHumanoid, false)
				watchedHumanoid = nil
			end
			update()
		end)
		toggleRow(addRow(), "Auto Evade", function(value)
			evade = value
			update()
		end)

		gui.Destroying:Connect(function()
			if loopOp then loopOp:Disconnect() end
			setSturdy(watchedHumanoid, false)
		end)
	end

	heading(addRow(22), "Hit Counter")
	counter = label({ Text = "", TextSize = 13, Size = UDim2.fromScale(1, 1) }, addRow(20))
	showCounter()
	connect(rowButtons(addRow(), { "Reset Counter" })[1].Activated, function()
		hits, damage, combo, best = 0, 0, 0, 0
		showCounter()
	end)

	connect(UserInputService.InputBegan, function(input)
		if not enabled or input.KeyCode ~= KEY or KEY == menuKey or UserInputService:GetFocusedTextBox() then return end
		if target then unlock() else lock() end
	end)

	gui.Destroying:Connect(function()
		if loop then loop:Disconnect() end
		if followLoop then followLoop:Disconnect() end
		if healthConnection then healthConnection:Disconnect() end
		restoreTurning()
		shared:Destroy()
	end)
end

---------------------------------------------------------------- Build

local function build()
	local old = playerGui:FindFirstChild(CONFIG.Name)
	if old then old:Destroy() end

	local gui = create("ScreenGui", {
		Name = CONFIG.Name,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
	}, playerGui)

	connect(gui.Destroying, function()
		for _, c in ipairs(connections) do c:Disconnect() end
	end)

	-- Fit small (mobile) screens
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local scale = math.clamp(math.min(viewport.X / (CONFIG.Width + 40), viewport.Y / (CONFIG.Height + 80)), 0.5, 1)

	local window = create("Frame", {
		Name = "Window",
		Size = UDim2.fromOffset(CONFIG.Width, CONFIG.Height),
		Position = UDim2.new(0.5, -CONFIG.Width * scale / 2, 0.5, -CONFIG.Height * scale / 2),
		BackgroundColor3 = THEME.Background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
	}, gui)
	corner(window, 12)
	create("UIStroke", { Color = THEME.Accent, Thickness = 1.5 }, window)
	create("UIScale", { Scale = scale }, window)

	-- Title bar
	local titleBar = create("Frame", {
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		Active = true,
	}, window)
	label({
		Text = CONFIG.Title, Font = Enum.Font.GothamBold, TextSize = 16,
		TextColor3 = THEME.Pink, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -100, 1, 0),
	}, titleBar)
	local minimizeButton = button({
		Text = "–", BackgroundColor3 = THEME.Panel,
		Position = UDim2.new(1, -70, 0, 6), Size = UDim2.fromOffset(28, 28),
	}, titleBar)
	local closeButton = button({
		Text = "X", BackgroundColor3 = THEME.Panel,
		Position = UDim2.new(1, -36, 0, 6), Size = UDim2.fromOffset(28, 28),
	}, titleBar)

	-- Sidebar and content
	local sidebar = create("Frame", {
		Position = UDim2.fromOffset(8, 44), Size = UDim2.new(0, 130, 1, -52),
		BackgroundColor3 = THEME.Sidebar, BorderSizePixel = 0,
	}, window)
	corner(sidebar)
	create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)
	create("UIPadding", {
		PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
	}, sidebar)

	local content = create("Frame", {
		Position = UDim2.fromOffset(146, 44), Size = UDim2.new(1, -154, 1, -52),
		BackgroundColor3 = THEME.Sidebar, BorderSizePixel = 0,
	}, window)
	corner(content)

	local minimized, fullSize = false, window.Size
	local function updateLayout()
		sidebar.Visible = not minimized
		content.Visible = not minimized
	end

	-- Tabs
	local pages, tabButtons = {}, {}

	local function selectTab(name)
		for tabName, page in pairs(pages) do
			local selected = tabName == name
			page.Visible = selected
			tween(tabButtons[tabName], 0.15, {
				BackgroundColor3 = selected and THEME.Accent or THEME.Panel,
				TextColor3 = selected and THEME.Text or THEME.Muted,
			})
		end
	end

	for index, name in ipairs(CONFIG.Tabs) do
		local tabButton = button({
			Name = name, Text = name, LayoutOrder = index,
			BackgroundColor3 = THEME.Panel, TextColor3 = THEME.Muted,
			Size = UDim2.new(1, 0, 0, 36),
		}, sidebar)
		tabButtons[name] = tabButton

		local page = create("ScrollingFrame", {
			Name = name, Visible = false,
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 4,
		}, content)
		pages[name] = page

		connect(tabButton.Activated, function() selectTab(name) end)
	end
	selectTab(CONFIG.Tabs[1])

	-- Resize handle
	local resizeHandle = button({
		Text = "//", TextColor3 = THEME.Pink, BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.fromOffset(26, 26), ZIndex = 5,
	}, window)
	resizeHandle.UIStroke:Destroy()

	local function setMinimized(value)
		if minimized == value then return end
		minimized = value
		if value then fullSize = window.Size end
		resizeHandle.Visible = not value
		updateLayout()
		tween(window, 0.2, { Size = value and UDim2.fromOffset(fullSize.X.Offset, 40) or fullSize })
		minimizeButton.Text = value and "+" or "–"
	end
	connect(minimizeButton.Activated, function() setMinimized(not minimized) end)

	-- Shared mouse/touch dragging
	local function makeDraggable(handle, onStart, onMove, onEnd)
		local active, startPosition

		connect(handle.InputBegan, function(input)
			if active then return end
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				active, startPosition = input, input.Position
				onStart(input.Position)
			end
		end)

		connect(UserInputService.InputChanged, function(input)
			if not active then return end
			local mouseMove = active.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			if input == active or mouseMove then
				onMove(input.Position - startPosition)
			end
		end)

		connect(UserInputService.InputEnded, function(input)
			if not active then return end
			local mouseUp = active.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1
			if input == active or mouseUp then
				active = nil
				if onEnd then onEnd() end
			end
		end)
	end

	local windowStart
	makeDraggable(titleBar, function()
		windowStart = window.Position
	end, function(delta)
		window.Position = UDim2.new(
			windowStart.X.Scale, windowStart.X.Offset + delta.X,
			windowStart.Y.Scale, windowStart.Y.Offset + delta.Y)
	end)

	local sizeStart
	makeDraggable(resizeHandle, function()
		sizeStart = window.Size
	end, function(delta)
		window.Size = UDim2.fromOffset(
			math.clamp(sizeStart.X.Offset + delta.X / scale, CONFIG.MinWidth, CONFIG.MaxWidth),
			math.clamp(sizeStart.Y.Offset + delta.Y / scale, CONFIG.MinHeight, CONFIG.MaxHeight))
	end)

	-- Visibility: X button, floating button (mobile) and keybind
	local openButton = button({
		Text = "MENU", BackgroundColor3 = THEME.Accent, Visible = false,
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(64, 36),
	}, gui)

	local loaded = false
	local function toggle()
		if loaded then window.Visible = not window.Visible end
	end
	connect(closeButton.Activated, toggle)
	connect(openButton.Activated, toggle)
	toastHolder = create("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(280, 300), BackgroundTransparency = 1,
	}, gui)
	create("UIListLayout", {
		Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, toastHolder)

	local function safe(name, callback, ...)
		local ok, result = pcall(callback, ...)
		if not ok then warn("[FightMenu] " .. name .. ": " .. tostring(result)) end
		return ok and result or nil
	end

	local ui = {}
	function ui.setTransparency(percent)
		for _, frame in ipairs({ window, sidebar, content }) do
			frame.BackgroundTransparency = percent / 100
		end
	end
	function ui.resetLayout()
		setMinimized(false)
		window.Size = UDim2.fromOffset(CONFIG.Width, CONFIG.Height)
		window.Position = UDim2.new(0.5, -CONFIG.Width * scale / 2, 0.5, -CONFIG.Height * scale / 2)
	end

	safe("Combat", buildCombat, setupPage(pages["Combat"]), gui, pages["Combat"], makeDraggable)
	-- Movement and ESP share one row list so they stack in order
	local miscRows = setupPage(pages["Misc"])
	safe("Movement", buildMovement, miscRows, pages["Misc"], gui, makeDraggable)
	safe("ESP", buildEsp, miscRows, pages["Misc"], gui, makeDraggable)
	local dumperRows = setupPage(pages["Game Dumper"])
	safe("Explorer", buildExplorer, dumperRows)
	safe("Dumper", buildDumper, dumperRows, gui)
	local settingsRows = setupPage(pages["Settings"])
	safe("Configs", buildConfigs, settingsRows)
	safe("Settings", buildSettings, settingsRows, pages["Settings"], gui, makeDraggable, window, ui)
	local assignKey = buildKeybind(settingsRows)
	ui.themes = safe("Themes", buildThemes, settingsRows, gui)

	-- One keyboard connection. "processed" is not used because Shift Lock also claims Right Shift
	connect(UserInputService.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard or UserInputService:GetFocusedTextBox() then return end
		if waitingForKey then
			if input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode ~= Enum.KeyCode.Escape then
				assignKey(input.KeyCode)
			end
		elseif input.KeyCode == menuKey then
			toggle()
		end
	end)

	connect(UserInputService.InputBegan, onHotkey)

	-- Loading animation
	local loader = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(260, 80), BackgroundColor3 = THEME.Background, BorderSizePixel = 0,
	}, gui)
	corner(loader, 12)
	label({ Text = "Loading...", Size = UDim2.new(1, 0, 0, 48) }, loader)
	local track = create("Frame", {
		Position = UDim2.fromOffset(20, 52), Size = UDim2.new(1, -40, 0, 8),
		BackgroundColor3 = THEME.Panel, BorderSizePixel = 0,
	}, loader)
	corner(track, 4)
	local fill = create("Frame", {
		Size = UDim2.fromScale(0, 1), BackgroundColor3 = THEME.Pink, BorderSizePixel = 0,
	}, track)
	corner(fill, 4)

	tween(fill, 1.2, { Size = UDim2.fromScale(1, 1) })
	task.delay(1.35, function()
		if not gui.Parent then return end
		loader:Destroy()
		loaded = true
		window.Visible = true
		openButton.Visible = true
		print("[FightMenu] Loaded")
	end)
end

local ok, message = xpcall(build, debug.traceback)
if not ok then
	warn("[FightMenu] Failed to load:\n" .. tostring(message))
	local broken = playerGui:FindFirstChild(CONFIG.Name)
	if broken then broken:Destroy() end
end