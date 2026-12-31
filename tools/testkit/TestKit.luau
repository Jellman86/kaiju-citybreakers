local p = game.Players.LocalPlayer
local T = {}
local R = game.ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlayerSettings")
function T.kind(k)
	p:SetAttribute("StudioInputKind", k)
end
function T.go(play)
	if play.map == "moon" then
		local t0 = os.clock()
		while not game.ReplicatedStorage:GetAttribute("MapReady_moon") and os.clock() - t0 < 45 do
			task.wait(0.2)
		end
	end
	p:SetAttribute("StayInBattle", true)
	R:FireServer({ leave = true })
	local t = os.clock()
	while p:GetAttribute("CharacterRole") ~= "Spectator" and os.clock() - t < 20 do
		task.wait()
	end
	local want = if play.side == "Kaiju" then "Kaiju" else "Human"
	while p:GetAttribute("CharacterRole") ~= want or not p:GetAttribute("RoundActive") do
		if not p:GetAttribute("Queued") and p:GetAttribute("CharacterRole") == "Spectator" then
			R:FireServer({ play = play })
		end
		task.wait(0.3)
		if os.clock() - t > 50 then
			break
		end
	end
	return tostring(p:GetAttribute("CharacterRole"))
		.. " "
		.. tostring(p:GetAttribute("AssignedCityId"))
		.. " "
		.. math.floor(os.clock() - t)
end
function T.errs()
	local e = {}
	for _, l in game.LogService:GetLogHistory() do
		if l.messageType == Enum.MessageType.MessageError then
			e[#e + 1] = l.message:sub(1, 300)
		end
	end
	return "ERR " .. table.concat(e, "\n")
end
local function visible(g)
	local a = g
	local sg = nil
	while a and a ~= p.PlayerGui do
		if a:IsA("GuiObject") and not a.Visible then
			return nil
		end
		if a:IsA("CanvasGroup") and a.GroupTransparency > 0.9 then
			return nil
		end
		if a:IsA("LayerCollector") then
			sg = a
			if not a.Enabled then
				return nil
			end
		end
		a = a.Parent
	end
	return sg
end
function T.audit()
	local out, shown, boxes = {}, {}, {}
	local vp = workspace.CurrentCamera.ViewportSize
	local inset = game:GetService("GuiService"):GetGuiInset()
	for _, g in p.PlayerGui:GetDescendants() do
		if
			(g:IsA("TextLabel") or g:IsA("TextButton"))
			and g.Text ~= ""
			and (g.TextTransparency < 0.9)
		then
			local sg = visible(g)
			if sg and sg:IsA("ScreenGui") then
				local ap, as = g.AbsolutePosition, g.AbsoluteSize
				if as.X > 1 and as.Y > 1 then
					local why = {}
					if not g.TextFits then
						why[#why + 1] = "CUT"
					end
					if g.TextBounds.X > as.X + 2 or g.TextBounds.Y > as.Y + 3 then
						why[#why + 1] = "OVER"
					end
					local y = ap.Y + inset.Y
					if ap.X < -2 or y < -2 or ap.X + as.X > vp.X + 2 or y + as.Y > vp.Y + 2 then
						why[#why + 1] = "OFF"
					end
					if #g.Text > 3 and g.TextSize < 11 and not g.TextScaled then
						why[#why + 1] = "TINY" .. g.TextSize
					end
					if g.TextScaled and #g.Text > 3 and g.TextBounds.Y < 8 then
						why[#why + 1] = "SMALL"
					end
					local box = {
						n = sg.Name .. ":" .. g.Name .. " '" .. g.ContentText
							:sub(1, 40)
							:gsub("\n", "/") .. "'",
						x0 = ap.X,
						y0 = y,
						x1 = ap.X + as.X,
						y1 = y + as.Y,
						sg = sg,
						o = sg.DisplayOrder,
						g = g,
					}
					if g.TextXAlignment == Enum.TextXAlignment.Left then
						box.x1 = ap.X + g.TextBounds.X
					elseif g.TextXAlignment == Enum.TextXAlignment.Center then
						local m = ap.X + as.X / 2
						box.x0 = m - g.TextBounds.X / 2
						box.x1 = m + g.TextBounds.X / 2
					else
						box.x0 = box.x1 - g.TextBounds.X
					end
					local my = (box.y0 + box.y1) / 2
					if g.TextYAlignment == Enum.TextYAlignment.Top then
						box.y1 = box.y0 + g.TextBounds.Y
					else
						box.y0 = my - g.TextBounds.Y / 2
						box.y1 = my + g.TextBounds.Y / 2
					end
					boxes[#boxes + 1] = box
					if #why > 0 then
						out[#out + 1] = table.concat(why, "+")
							.. " "
							.. box.n
							.. " box "
							.. math.floor(as.X)
							.. "x"
							.. math.floor(as.Y)
							.. " text "
							.. math.floor(g.TextBounds.X)
							.. "x"
							.. math.floor(g.TextBounds.Y)
					end
					shown[#shown + 1] = g.ContentText:gsub("\n", "/")
				end
			end
		end
	end
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a, b = boxes[i], boxes[j]
			if
				#a.g.Text > 2
				and #b.g.Text > 2
				and not (a.sg.Name == "TacticalMapHud" and b.sg == a.sg)
				and a.x0 < b.x1 - 2
				and b.x0 < a.x1 - 2
				and a.y0 < b.y1 - 2
				and b.y0 < a.y1 - 2
			then
				out[#out + 1] = "LAP " .. a.n .. " & " .. b.n
			end
		end
	end
	return "VP "
		.. tostring(vp)
		.. "\nBAD\n"
		.. table.concat(out, "\n")
		.. "\nSHOWN\n"
		.. table.concat(shown, " | ")
end
-- where to click to press the control showing this text (dx: notch offset of the simulated phone)
function T.at(text)
	for _, g in p.PlayerGui:GetDescendants() do
		if (g:IsA("TextLabel") or g:IsA("TextButton")) and g.Text == text and visible(g) then
			local b = g
			while b and not b:IsA("GuiButton") do
				b = b.Parent
			end
			b = b or g
			local c = b.AbsolutePosition + b.AbsoluteSize / 2
			return math.floor(c.X) .. "," .. math.floor(c.Y) .. " " .. b:GetFullName()
		end
	end
	return "none"
end
function T.walkToPad()
	local rs = game:GetService("RunService")
	rs:BindToRenderStep("tw", 400, function()
		p:Move(Vector3.new(0, 0, -1), true)
	end)
	for i = 1, 60 do
		task.wait(0.2)
		if
			p:GetAttribute("PlayPanelOpen")
			or (p.PlayerGui:FindFirstChild("ChooserHud") and p.PlayerGui.ChooserHud.Enabled)
		then
			break
		end
	end
	rs:UnbindFromRenderStep("tw")
	p:Move(Vector3.zero)
	task.wait(1)
end
-- Looks from one place to another with nothing on the screen; the body goes along so that it streams in.
T.off = {}
-- Gives the game its camera and its screen back.
function T.back()
	T.dark = false
	pcall(function()
		game:GetService("RunService"):UnbindFromRenderStep("TKLook")
	end)
	for g in T.off do
		g.Enabled = true
	end
	T.off = {}
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
end
-- Looks from the side of the kaiju (r right, b ahead, u up) for some seconds, then back.
function T.side(r, b, u, secs, dark)
	local k = require(game.ReplicatedStorage.Shared.KaijuLocator).Character()
	local q = k:GetPivot()
	local f = (q.LookVector * Vector3.new(1, 0, 1)).Unit
	local s = f:Cross(Vector3.yAxis)
	local a = q.Position + f * b + s * r + Vector3.new(0, u, 0)
	local c = q.Position + f * 30
	if dark then
		T.look(a.X, a.Y, a.Z, c.X, c.Y, c.Z)
	else
		local at = CFrame.lookAt(a, c)
		game:GetService("RunService"):BindToRenderStep("TKLook", 3000, function()
			workspace.CurrentCamera.CFrame = at
		end)
	end
	task.delay(secs, T.back)
end
function T.look(fx, fy, fz, tx, ty, tz)
	local run = game:GetService("RunService")
	local at = CFrame.lookAt(Vector3.new(fx, fy, fz), Vector3.new(tx, ty, tz))
	pcall(function()
		run:UnbindFromRenderStep("TKLook")
	end)
	run:BindToRenderStep("TKLook", 3000, function()
		workspace.CurrentCamera.CFrame = at
	end)
	for _, g in game.Players.LocalPlayer.PlayerGui:GetDescendants() do
		if (g:IsA("ScreenGui") or g:IsA("BillboardGui")) and g.Enabled then
			T.off[g] = true
			g.Enabled = false
		end
	end
	T.dark = true
	if not T.hiding then
		T.hiding = true
		game.Players.LocalPlayer.PlayerGui.DescendantAdded:Connect(function(g)
			if g:IsA("ScreenGui") or g:IsA("BillboardGui") then
				task.defer(function()
					if T.dark then
						T.off[g] = true
						g.Enabled = false
					end
				end)
			end
		end)
		-- Last thing before each frame is drawn, after the game has had its say, or it flickers.
		run:BindToRenderStep("TKHide", 9000, function()
			for _, g in game.Players.LocalPlayer.PlayerGui:GetChildren() do
				if T.dark and g:IsA("ScreenGui") and g.Enabled then
					T.off[g] = true
					g.Enabled = false
				end
			end
		end)
	end
	return "looking"
end

-- On the server: the computer's kaiju pinned to a place, a commander held in the air
-- beside it, and a laser that never misses.
local function placeFrame(id)
	local WP = require(game.ReplicatedStorage.Shared.World.WorldPlan)
	return require(game.ReplicatedStorage.Shared.World.WildLayout).Frame(WP.WildPlace(id))
end
function T.see(id, a, b)
	local f = placeFrame(id)
	local p1, q = f * a, f * b
	T.look(p1.X, p1.Y, p1.Z, q.X, q.Y, q.Z)
end
-- server: stands the player in a special place
function T.goTo(who, id, x, y, z)
	who.Character:PivotTo(placeFrame(id) * CFrame.new(x, y, z))
end
-- Puts whoever plays the kaiju `back` studs short of `c`, going the way the camera looks.
function T.face(who, c, back, look)
	local WP = require(game.ReplicatedStorage.Shared.World.WorldPlan)
	look = (look * Vector3.new(1, 0, 1)).Unit
	local from = c - look * back
	local y = WP.BaseHeight(from.X, from.Z)
	local at = Vector3.new(from.X, y + 62, from.Z)
	who.Character:PivotTo(CFrame.lookAt(at, at + look))
end
function T.keep(who)
	task.spawn(function()
		while who.Parent do
			local h = who.Character and who.Character:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and not _G.nokeep then
				h.Health = h.MaxHealth
			end
			task.wait(0.4)
		end
	end)
end
-- client: takes hold of the kaiju as soon as the game offers it
function T.ride()
	local PPS = game:GetService("ProximityPromptService")
	PPS.PromptShown:Connect(function(x)
		if x.Name == "ClimbPrompt" then
			task.wait(0.1)
			x:InputHoldBegin()
			task.wait(0.1)
			x:InputHoldEnd()
		end
	end)
end
function T.stage()
	local RS, SS = game.ReplicatedStorage, game:GetService("ServerStorage")
	local WC = require(RS.Shared.WeaponContract)
	local WP = require(RS.Shared.World.WorldPlan)
	local CS = game:GetService("CollectionService")
	local H = {}
	H.p = game.Players:GetPlayers()[1]
	function H.k()
		return CS:GetTagged("AiKaiju")[1]
	end
	function H.ground(x, z)
		local r = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1200, 0))
		return if r then r.Position.Y else WP.BaseHeight(x, z)
	end
	function H.arm()
		H.p:SetAttribute(WC.OwnedPrefix .. "Designator", true)
		H.p:SetAttribute(WC.EquippedAttribute, "Designator")
	end
	function H.dome(id)
		local c = WP.CitiesOf(id)[1]
		local d = WP.DomeOf(c)
		return d.center
	end
	function H.pin(x, z)
		local y = H.ground(x, z)
		local hk = H.k()
		H.at = CFrame.new(
			x,
			y
				+ (
					if hk
						then hk:FindFirstChildOfClass("Humanoid").HipHeight
							+ hk.HumanoidRootPart.Size.Y / 2
						else 52
				),
			z
		)
		if not H.loop then
			H.loop = game:GetService("RunService").Heartbeat:Connect(function()
				local k = H.k()
				if H.at and k then
					k:PivotTo(H.at)
					k:FindFirstChildOfClass("Humanoid").Health = 4000
				end
			end)
		end
	end
	function H.hold(d, deg, up)
		local r = H.p.Character.HumanoidRootPart
		r.Anchored = true
		local h = H.p.Character:FindFirstChildOfClass("Humanoid")
		h.MaxHealth = 1e6
		h.Health = 1e6
		local at = H.at.Position
		local a = math.rad(deg)
		local x, z = at.X + math.cos(a) * d, at.Z + math.sin(a) * d
		local y = H.ground(x, z) + 4 + (up or 0)
		H.p.Character:PivotTo(CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(at.X, y, at.Z)))
		return tostring(Vector3.new(x, y, z) // 1)
	end
	function H.laser(secs)
		task.spawn(function()
			local t = os.clock()
			while os.clock() - t < secs do
				local k = H.k()
				if k then
					local r = H.p.Character.HumanoidRootPart
					local best = k.HumanoidRootPart.Position
					local from = best + Vector3.new(0, 120, 0) + (r.Position - best).Unit * 60
					SS.StrikeTest:Invoke("Paint", H.p, H.p.Character, from, (best - from).Unit, 900)
				end
				task.wait(0.1)
			end
		end)
	end
	return H
end
-- On the client: the camera behind the commander, looking past the kaiju.
function T.follow(back, up, side, lift)
	local run = game:GetService("RunService")
	pcall(function()
		run:UnbindFromRenderStep("KFace")
	end)
	if not back then
		return
	end
	T.lift = lift or 0
	run:BindToRenderStep("KFace", 2900, function()
		local c = workspace.CurrentCamera
		local k = game:GetService("CollectionService"):GetTagged("AiKaiju")[1]
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if k and r then
			local to = k:GetPivot().Position
			local flat = ((to - r.Position) * Vector3.new(1, 0, 1)).Unit
			local s = flat:Cross(Vector3.yAxis)
			c.CFrame = CFrame.lookAt(
				r.Position - flat * back + s * side + Vector3.new(0, up, 0),
				to + Vector3.new(0, T.lift, 0)
			)
		end
	end)
end
local run = game:GetService("RunService")
function T.orbit(o)
	local who = o.who
		or function()
			return require(game.ReplicatedStorage.Shared.KaijuLocator).Character()
		end
	local k = who()
	local base = k:GetPivot()
	local f = ((o.fwd or base.LookVector) * Vector3.new(1, 0, 1)).Unit
	local c = base.Position
	local t0 = os.clock()
	pcall(function()
		run:UnbindFromRenderStep("TKLook")
	end)
	local function l(a, b, t)
		b = b or a
		return a + (b - a) * t
	end
	run:BindToRenderStep("TKLook", 3000, function(dt)
		local t = math.clamp((os.clock() - t0) / o.secs, 0, 1)
		local e = t * t * (3 - 2 * t)
		if o.linear then
			e = t
		end
		if not o.still then
			local m = who()
			if m then
				c = c:Lerp(m:GetPivot().Position, 1 - math.exp(-dt * (o.lag or 6)))
			end
		end
		local dir = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(l(o.a0, o.a1, e))) * f
		local from = c + dir * l(o.d0, o.d1, e) + Vector3.new(0, l(o.h0, o.h1, e), 0)
		local cam = workspace.CurrentCamera
		cam.FieldOfView = l(o.fov or 60, o.fov1, e)
		cam.CFrame = CFrame.lookAt(from, c + Vector3.new(0, l(o.lift or 0, o.lift1, e), 0))
	end)
	return "orbit"
end
-- From one place to another, looking at two others.
function T.fly(o)
	pcall(function()
		run:UnbindFromRenderStep("TKLook")
	end)
	local t0 = os.clock()
	run:BindToRenderStep("TKLook", 3000, function()
		local t = math.clamp((os.clock() - t0) / o.secs, 0, 1)
		local e = o.linear and t or t * t * (3 - 2 * t)
		workspace.CurrentCamera.FieldOfView = o.fov or 60
		workspace.CurrentCamera.CFrame = CFrame.lookAt(o.a:Lerp(o.b, e), o.la:Lerp(o.lb or o.la, e))
	end)
	return "fly"
end

-- client: nothing on the screen but the ScreenGuis named; T.unclean() brings them back
T.offs = {}
T.keepGui = {}
local function sweep()
	if not T.cleaning then
		return
	end
	local pg = game.Players.LocalPlayer.PlayerGui
	for _, g in pg:GetDescendants() do
		if
			(g:IsA("ScreenGui") or g:IsA("BillboardGui"))
			and g.Enabled
			and not T.keepGui[g.Name]
		then
			T.offs[g] = true
			g.Enabled = false
		end
	end
end
function T.clean(...)
	game:GetService("UserInputService").MouseIconEnabled = false
	T.keepGui = {}
	for _, n in { ... } do
		T.keepGui[n] = true
	end
	T.cleaning = true
	if not T.cleaner then
		T.cleaner = true
		game:GetService("RunService"):BindToRenderStep("TKClean", 9100, sweep)
		for _, g in game.Players.LocalPlayer.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") then
				g:GetPropertyChangedSignal("Enabled"):Connect(sweep)
			end
		end
	end
	sweep()
end
function T.unclean()
	game:GetService("UserInputService").MouseIconEnabled = true
	T.cleaning = false
	for g in T.offs do
		if g.Parent then
			g.Enabled = true
		end
	end
	T.offs = {}
end
function T.guns(who, tier)
	local SS = game.ServerStorage
	local o = {}
	for _, g in
		{ { -416, -2640 }, { -384, -2640 }, { -418, -2600 }, { -382, -2600 }, { -400, -2570 } }
	do
		o[#o + 1] = tostring(SS.GunTier:Invoke(Vector3.new(g[1], 20, g[2]), tier))
	end
	return table.concat(o, ", ")
end
function T.build()
	local R2 = game.ReplicatedStorage.Remotes.TurretAction
	for i, g in
		{
			{ "Rocket", -416, -2640 },
			{ "Rocket", -384, -2640 },
			{ "Cannon", -418, -2600 },
			{ "Rocket", -382, -2600 },
			{ "Cannon", -400, -2570 },
		}
	do
		local r = workspace:Raycast(Vector3.new(g[2], 60, g[3]), Vector3.new(0, -100, 0))
		R2:FireServer({
			action = "place",
			archetype = g[1],
			position = r and r.Position or Vector3.new(g[2], 14, g[3]),
		})
		task.wait(0.5)
	end
end
function T.uncam()
	pcall(function()
		run:UnbindFromRenderStep("TKLook")
	end)
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
end
return T
