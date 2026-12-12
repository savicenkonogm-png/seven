local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local state = {
	antiHit = false,
	autoTpEgg = false,
	antiRagdoll = false,
	guiVisible = true,
	minimized = false,
	savedCFrame = nil,
	tpCooldown = false,
	lastHealth = nil
}

local function getRoot(char)
	return char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
end

local function getHumanoid(char)
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function setBasePosition()
	local char = player.Character
	local root = getRoot(char)
	if root then
		state.savedCFrame = root.CFrame
	end
end

local function hasEggInCharacter(char)
	if not char then return false end
	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") or item:IsA("BasePart") or item:IsA("Model") then
			local n = string.lower(item.Name)
			if string.find(n, "egg") or string.find(n, "яйц") or string.find(n, "яйч") then
				return true
			end
		end
	end
	return false
end

local function findEggDropPart()
	local keywords = {"base", "drop", "deposit", "delivery", "goal", "point", "deliver", "баз", "здач", "точк", "egg"}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") then
			local lowerName = string.lower(obj.Name)
			for _, kw in ipairs(keywords) do
				if string.find(lowerName, kw) and not obj:IsDescendantOf(player.Character or Workspace) then
					if string.find(lowerName, "base") or string.find(lowerName, "drop") or string.find(lowerName, "deposit") or string.find(lowerName, "delivery") or string.find(lowerName, "баз") or string.find(lowerName, "здач") then
						return obj.CFrame + Vector3.new(0, 3, 0)
					end
				end
			end
		end
	end
	return state.savedCFrame
end

local function teleportToBaseWithEgg()
	if state.tpCooldown then return end
	state.tpCooldown = true
	task.wait(0.1)
	if state.autoTpEgg and hasEggInCharacter(player.Character) then
		local char = player.Character
		local root = getRoot(char)
		local targetCF = findEggDropPart() or state.savedCFrame
		if root and targetCF then
			root.CFrame = targetCF
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end
	task.wait(0.5)
	state.tpCooldown = false
end

local function clearKnockbackForces(char)
	for _, obj in ipairs(char:GetDescendants()) do
		if obj:IsA("BodyVelocity") or obj:IsA("BodyAngularVelocity") or obj:IsA("BodyPosition") or obj:IsA("BodyGyro") or obj:IsA("LinearVelocity") or obj:IsA("AngularVelocity") or obj:IsA("VectorForce") then
			obj:Destroy()
		end
	end
end

local function applyAntiRagdoll(char)
	if not char then return end
	local hum = getHumanoid(char)
	local root = getRoot(char)
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		if state.antiRagdoll and (hum:GetState() == Enum.HumanoidStateType.Ragdoll or hum:GetState() == Enum.HumanoidStateType.FallingDown) then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		hum.PlatformStand = false
	end
	if root and state.antiRagdoll then
		root.Anchored = false
	end
	for _, obj in ipairs(char:GetDescendants()) do
		if obj:IsA("BallSocketConstraint") or obj:IsA("HingeConstraint") then
			if state.antiRagdoll then
				obj.Enabled = false
			end
		elseif obj:IsA("Motor6D") then
			obj.Enabled = true
		end
	end
	if state.antiRagdoll then
		clearKnockbackForces(char)
	end
end

local function applyAntiHit(char)
	if not char or not state.antiHit then return end
	local hum = getHumanoid(char)
	local root = getRoot(char)

	clearKnockbackForces(char)

	if hum then
		if hum.MaxHealth <= 0 then
			hum.MaxHealth = 100
		end
		if state.lastHealth == nil or hum.Health < state.lastHealth or hum.Health < hum.MaxHealth then
			hum.Health = hum.MaxHealth
		end
		state.lastHealth = hum.Health
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	end

	if root then
		local vel = root.AssemblyLinearVelocity
		if vel.Magnitude > 65 then
			root.AssemblyLinearVelocity = vel.Unit * 16
		end
		root.AssemblyAngularVelocity = Vector3.zero
	end

	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function bindHitProtection(char)
	if not char then return end
	local hum = getHumanoid(char)
	if hum then
		state.lastHealth = hum.Health
		hum.HealthChanged:Connect(function(newHealth)
			if state.antiHit and newHealth < hum.MaxHealth then
				hum.Health = hum.MaxHealth
				state.lastHealth = hum.MaxHealth
			end
		end)
	end
	char.DescendantAdded:Connect(function(desc)
		if state.antiHit then
			if desc:IsA("BodyVelocity") or desc:IsA("BodyAngularVelocity") or desc:IsA("LinearVelocity") or desc:IsA("AngularVelocity") or desc:IsA("VectorForce") then
				task.defer(function()
					if desc and desc.Parent then
						desc:Destroy()
					end
				end)
			end
		end
	end)
end

local existingGui = playerGui:FindFirstChild("EggCheatGui")
if existingGui then
	existingGui:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "EggCheatGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local statsBadge = Instance.new("Frame")
statsBadge.Name = "StatsBadge"
statsBadge.Size = UDim2.new(0, 175, 0, 32)
statsBadge.Position = UDim2.new(0, 14, 0, 14)
statsBadge.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
statsBadge.BackgroundTransparency = 0.1
statsBadge.BorderSizePixel = 0
statsBadge.Active = true
statsBadge.Draggable = true
statsBadge.Parent = screenGui

local statsCorner = Instance.new("UICorner")
statsCorner.CornerRadius = UDim.new(0, 8)
statsCorner.Parent = statsBadge

local statsStroke = Instance.new("UIStroke")
statsStroke.Color = Color3.fromRGB(60, 130, 255)
statsStroke.Thickness = 1.2
statsStroke.Parent = statsBadge

local statsLabel = Instance.new("TextLabel")
statsLabel.Size = UDim2.new(1, -12, 1, 0)
statsLabel.Position = UDim2.new(0, 6, 0, 0)
statsLabel.BackgroundTransparency = 1
statsLabel.Font = Enum.Font.GothamBold
statsLabel.TextSize = 13
statsLabel.TextColor3 = Color3.fromRGB(235, 242, 255)
statsLabel.Text = "FPS: 60 | PING: 0 ms"
statsLabel.Parent = statsBadge

local toggleGuiBtn = Instance.new("TextButton")
toggleGuiBtn.Name = "ToggleGuiButton"
toggleGuiBtn.Size = UDim2.new(0, 115, 0, 32)
toggleGuiBtn.Position = UDim2.new(0, 198, 0, 14)
toggleGuiBtn.BackgroundColor3 = Color3.fromRGB(32, 96, 224)
toggleGuiBtn.BorderSizePixel = 0
toggleGuiBtn.Active = true
toggleGuiBtn.Draggable = true
toggleGuiBtn.Font = Enum.Font.GothamBold
toggleGuiBtn.TextSize = 13
toggleGuiBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleGuiBtn.Text = "GUI: ON"
toggleGuiBtn.Parent = screenGui

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 8)
toggleCorner.Parent = toggleGuiBtn

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 270, 0, 255)
mainFrame.Position = UDim2.new(0, 14, 0, 56)
mainFrame.BackgroundColor3 = Color3.fromRGB(18, 20, 27)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 10)
mainCorner.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(48, 56, 74)
mainStroke.Thickness = 1.2
mainStroke.Parent = mainFrame

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 36)
header.BackgroundColor3 = Color3.fromRGB(25, 29, 39)
header.BorderSizePixel = 0
header.Parent = mainFrame

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 10)
headerCorner.Parent = header

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -76, 1, 0)
titleLabel.Position = UDim2.new(0, 12, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 14
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.TextColor3 = Color3.fromRGB(240, 244, 255)
titleLabel.Text = "EGG HUB"
titleLabel.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.new(0, 26, 0, 26)
minBtn.Position = UDim2.new(1, -62, 0, 5)
minBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 68)
minBtn.BorderSizePixel = 0
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
minBtn.Text = "-"
minBtn.Parent = header

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 6)
minCorner.Parent = minBtn

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 26, 0, 26)
closeBtn.Position = UDim2.new(1, -32, 0, 5)
closeBtn.BackgroundColor3 = Color3.fromRGB(190, 48, 58)
closeBtn.BorderSizePixel = 0
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 13
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Text = "X"
closeBtn.Parent = header

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -20, 1, -48)
content.Position = UDim2.new(0, 10, 0, 42)
content.BackgroundTransparency = 1
content.Parent = mainFrame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = content

local function makeToggle(labelText, order, stateKey, onToggle)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.LayoutOrder = order
	btn.BackgroundColor3 = Color3.fromRGB(32, 37, 49)
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.TextColor3 = Color3.fromRGB(235, 240, 250)
	btn.Text = labelText .. ": OFF"
	btn.Parent = content

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(65, 75, 96)
	stroke.Thickness = 1
	stroke.Parent = btn

	local function refresh()
		local active = state[stateKey]
		btn.Text = labelText .. (active and ": ON" or ": OFF")
		btn.BackgroundColor3 = active and Color3.fromRGB(28, 125, 78) or Color3.fromRGB(32, 37, 49)
		stroke.Color = active and Color3.fromRGB(64, 215, 130) or Color3.fromRGB(65, 75, 96)
	end

	btn.MouseButton1Click:Connect(function()
		state[stateKey] = not state[stateKey]
		refresh()
		if onToggle then
			onToggle(state[stateKey])
		end
	end)

	return refresh
end

local function makeActionButton(labelText, order, onClick)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.LayoutOrder = order
	btn.BackgroundColor3 = Color3.fromRGB(45, 78, 145)
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Text = labelText
	btn.Parent = content

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

	btn.MouseButton1Click:Connect(onClick)
	return btn
end

makeToggle("ANTI HIT", 1, "antiHit", function(enabled)
	if enabled and player.Character then
		bindHitProtection(player.Character)
		applyAntiHit(player.Character)
	end
end)

makeToggle("EGG TP 0.1s -> BASE", 2, "autoTpEgg", function(enabled)
	if enabled and hasEggInCharacter(player.Character) then
		task.spawn(teleportToBaseWithEgg)
	end
end)

makeToggle("ANTI RAGDOLL", 3, "antiRagdoll", function(enabled)
	if enabled and player.Character then
		applyAntiRagdoll(player.Character)
	end
end)

makeActionButton("SET BASE POS", 4, function()
	setBasePosition()
end)

local function setGuiVisible(vis)
	state.guiVisible = vis
	mainFrame.Visible = vis and not state.minimized
	toggleGuiBtn.Text = vis and "GUI: ON" or "GUI: OFF"
	toggleGuiBtn.BackgroundColor3 = vis and Color3.fromRGB(32, 96, 224) or Color3.fromRGB(65, 72, 88)
end

toggleGuiBtn.MouseButton1Click:Connect(function()
	setGuiVisible(not state.guiVisible)
end)

minBtn.MouseButton1Click:Connect(function()
	state.minimized = not state.minimized
	mainFrame.Visible = state.guiVisible and not state.minimized
	minBtn.Text = state.minimized and "+" or "-"
end)

closeBtn.MouseButton1Click:Connect(function()
	setGuiVisible(false)
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == Enum.KeyCode.RightShift then
		setGuiVisible(not state.guiVisible)
	end
end)

local function hookCharacter(char)
	task.wait(0.25)
	if not state.savedCFrame then
		setBasePosition()
	end
	bindHitProtection(char)
	applyAntiRagdoll(char)
	char.ChildAdded:Connect(function()
		if state.autoTpEgg and hasEggInCharacter(char) then
			task.spawn(teleportToBaseWithEgg)
		end
	end)
end

if player.Character then
	task.spawn(hookCharacter, player.Character)
end

player.CharacterAdded:Connect(function(char)
	hookCharacter(char)
end)

local frameCount = 0
local elapsedTime = 0
local currentFps = 60
local currentPing = 0

RunService.RenderStepped:Connect(function(dt)
	frameCount += 1
	elapsedTime += dt
	if elapsedTime >= 0.25 then
		currentFps = math.clamp(math.round(frameCount / elapsedTime), 1, 999)
		frameCount = 0
		elapsedTime = 0
		local pingItem = Stats.Network.ServerStatsItem:FindFirstChild("Data Ping")
		if pingItem then
			currentPing = math.round(pingItem:GetValue())
		end
		statsLabel.Text = string.format("FPS: %d | PING: %d ms", currentFps, currentPing)
	end

	local char = player.Character
	if char then
		if state.antiRagdoll then
			applyAntiRagdoll(char)
		end
		if state.antiHit then
			applyAntiHit(char)
		end
		if state.autoTpEgg and hasEggInCharacter(char) then
			task.spawn(teleportToBaseWithEgg)
		end
	end
end)
