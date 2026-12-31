--!strict

-- Other languages take more room than English. Roblox puts the translation into
-- each label by itself (src/localization), but `TextFits` and `TextBounds` go on
-- describing the English, so this looks the words up, measures them, and makes the
-- letters smaller in any label where they would be cut off. Labels that scale or
-- grow are left to Roblox, which does take the translation into account. In English
-- it does nothing: every label has been laid out to fit.
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local TextFit = require(script.Parent.TextFit)

-- In Studio, set to true on LocalizationService to have this on in English too.
local OVERRIDE = "StudioLocaleFit"
-- Never less than this share of the English size, nor under this many pixels.
local SMALLEST_SHARE = 0.55
local SMALLEST = 8
local ANY_WIDTH = 100000
-- How many measurements are kept.
local REMEMBERED = 800

type Text = TextLabel | TextButton
type Size = { base: number, mine: number }

local LocaleFit = {}

-- Set on a screen that makes its own words fit.
LocaleFit.OwnFitAttribute = "FitsItself"
LocaleFit.MovedAttribute = "WordsMoved"

local player = Players.LocalPlayer
local translators = {} :: { Translator }
local sizes = setmetatable({} :: { [Text]: Size }, { __mode = "k" })
local waiting = {} :: { [Text]: boolean }
local watching = false

local function isWanted(): boolean
	if RunService:IsStudio() and LocalizationService:GetAttribute(OVERRIDE) == true then
		return true
	end
	return string.sub(string.lower(player.LocaleId), 1, 2) ~= "en"
end

-- The words as the player sees them.
function LocaleFit.Say(words: string): string
	for _, translator in translators do
		local ok, said = pcall(translator.Translate, translator, game, words)
		if ok and said ~= words then
			return said
		end
	end
	return words
end

-- Only the loop below measures, one label at a time, so one set of these will do.
local question = Instance.new("GetTextBoundsParams")
local measured = {} :: { [string]: Vector2 }
local measuredCount = 0

local function measure(label: Text, words: string, size: number, width: number): Vector2
	local font = label.FontFace
	local key = `{font.Family}|{font.Weight.Value}|{size}|{math.floor(width)}|{words}`
	local known = measured[key]
	if not known then
		question.Text = words
		question.Font = font
		question.Size = size
		question.Width = width
		known = TextService:GetTextBoundsAsync(question)
		if measuredCount >= REMEMBERED then
			table.clear(measured)
			measuredCount = 0
		end
		measured[key] = known
		measuredCount += 1
	end
	return Vector2.new(known.X, known.Y * label.LineHeight)
end

-- For a screen that is drawn again and again: gives a label the size it has in English,
-- without undoing what was done here to fit it.
function LocaleFit.SetTextSize(label: Text, wanted: number)
	local size = sizes[label]
	if not size then
		label.TextSize = wanted
	elseif size.base ~= wanted then
		size.base, size.mine = wanted, wanted
		label.TextSize = wanted
		waiting[label] = true
	end
end

-- The room inside a label in the units of its TextSize.
local function room(label: Text): Vector2
	local scale = 1
	local at: Instance? = label
	while at and not at:IsA("LayerCollector") do
		local own = at:FindFirstChildOfClass("UIScale")
		scale *= if own then own.Scale else 1
		at = at.Parent
	end
	local top = if at then at:FindFirstChildOfClass("UIScale") else nil
	scale *= if top then top.Scale else 1
	local space = label.AbsoluteSize / math.max(scale, 0.01)
	local padding = label:FindFirstChildOfClass("UIPadding")
	if padding then
		space -= Vector2.new(
			padding.PaddingLeft.Offset + padding.PaddingRight.Offset,
			padding.PaddingTop.Offset + padding.PaddingBottom.Offset
		)
	end
	return space
end

local function shrink(label: Text)
	-- One whose words have moved to a label of their own (Look.Dress) shows nothing.
	if label:GetAttribute(LocaleFit.MovedAttribute) == true then
		return
	end
	if label.TextScaled or label.AutomaticSize ~= Enum.AutomaticSize.None then
		return
	end
	local space = room(label)
	if space.X < 1 or space.Y < 1 or label.Text == "" then
		return
	end
	local size = sizes[label]
	if not size then
		size = { base = label.TextSize, mine = label.TextSize }
		sizes[label] = size
	elseif label.TextSize ~= size.mine then
		-- Somebody else has changed it since.
		size.base = label.TextSize
	end
	local base = size.base
	local now = base
	local words = LocaleFit.Say(label.Text)
	-- A paragraph put together by `Say` is in the player's language already.
	local isReady = words == label.Text
	if TextFit.HasWords(words) and (not isReady or label.TextWrapped) then
		local width = if label.TextWrapped then space.X else ANY_WIDTH
		-- Where the English is let out of its box, the translation may go as far.
		local allowed = if isReady
			then space
			else measure(label, label.Text, base, width):Max(space)
		local word = if label.TextWrapped then TextFit.LongestWord(words) else words
		local least = math.max(math.min(SMALLEST, base), math.floor(base * SMALLEST_SHARE))
		now = TextFit.Largest(least, base, function(candidate)
			-- A word too long for its line would be broken in two.
			return (word == "" or measure(label, word, candidate, ANY_WIDTH).X <= allowed.X)
				and measure(label, words, candidate, width).Y <= allowed.Y
		end)
	end
	size.mine = now
	label.TextSize = now
end

local function watch(instance: Instance)
	if not (instance:IsA("TextLabel") or instance:IsA("TextButton")) then
		return
	end
	local label = instance :: Text
	local screen = label:FindFirstAncestorWhichIsA("LayerCollector")
	if screen and screen:GetAttribute(LocaleFit.OwnFitAttribute) == true then
		return
	end
	local function later()
		waiting[label] = true
	end
	label:GetPropertyChangedSignal("Text"):Connect(later)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(later)
	label:GetPropertyChangedSignal("TextSize"):Connect(function()
		local size = sizes[label]
		if size and label.TextSize ~= size.mine then
			later()
		end
	end)
	later()
end

local function watchAll(root: Instance)
	root.DescendantAdded:Connect(watch)
	for _, instance in root:GetDescendants() do
		watch(instance)
	end
end

local function watchEverything()
	watching = true
	watchAll(player:WaitForChild("PlayerGui"))
	task.spawn(function()
		watchAll(Workspace:WaitForChild(LobbyContract.FolderName))
	end)
	-- Measuring may have to wait for a font, so this is a loop and not an event.
	-- Once a frame at most for each label, however often its words change.
	task.spawn(function()
		while true do
			-- More may be added while one is being measured.
			local batch = table.clone(waiting)
			table.clear(waiting)
			for label in batch do
				if label.Parent then
					local ok, problem = pcall(shrink, label)
					if not ok then
						warn(`LocaleFit: {problem}`)
					end
				end
			end
			RunService.PreRender:Wait()
		end
	end)
end

-- The player can change language in the Roblox menu at any time.
local function useLanguage()
	table.clear(translators)
	if not isWanted() then
		for label in sizes do
			waiting[label] = true
		end
		return
	end
	local locale = player.LocaleId
	for _, child in LocalizationService:GetChildren() do
		if child:IsA("LocalizationTable") then
			table.insert(translators, child:GetTranslator(locale))
		end
	end
	if not watching then
		watchEverything()
	end
	task.spawn(function()
		-- Languages that only Roblox's automatic translation covers. Not in Studio.
		local ok, own = pcall(function()
			return LocalizationService:GetTranslatorForPlayerAsync(player)
		end)
		if ok and player.LocaleId == locale then
			table.insert(translators, own)
			for label in sizes do
				waiting[label] = true
			end
		end
	end)
end

function LocaleFit.Start()
	useLanguage()
	player:GetPropertyChangedSignal("LocaleId"):Connect(useLanguage)
end

return table.freeze(LocaleFit)
