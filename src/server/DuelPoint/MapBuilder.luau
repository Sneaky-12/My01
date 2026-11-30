--!strict
--[[
	DuelPoint :: MapBuilder (server)
	Membangun arena duel secara prosedural supaya proyek bisa langsung
	dijalankan tanpa aset tambahan.

	Struktur:
	- Platform utama dengan border
	- 4 platform sudut (jump pad feel) + cover batu
	- Menara tengah dengan tangga
	- Jalan sempit (catwalk) menghubungkan menara ke dua sisi
	- Spawn point di dua ujung berlawanan

	Semua Instance baru ditaruh di Workspace/DuelArena.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Util = require(ReplicatedStorage.DuelPoint.Util)

local MapBuilder = {}

local ROOT_NAME = "DuelArena"

-- Level permukaan lantai arena. Semua bangunan dibangun relatif terhadap
-- GROUND = 0 (permukaan atas lantai), sehingga tidak ada part yang salah Y.
local GROUND = 0

local PALETTE = {
	floor = Color3.fromRGB(38, 41, 50),
	floorAccent = Color3.fromRGB(58, 63, 76),
	border = Color3.fromRGB(24, 26, 32),
	cover = Color3.fromRGB(52, 57, 68),
	coverAccent = Color3.fromRGB(255, 196, 76),
	tower = Color3.fromRGB(44, 48, 60),
	spawn = Color3.fromRGB(96, 220, 180),
	spawnEnemy = Color3.fromRGB(255, 84, 112),
	neon = Color3.fromRGB(255, 196, 76),
}

local function ensureRoot(): Folder
	local existing = Workspace:FindFirstChild(ROOT_NAME)
	if existing and existing:IsA("Folder") then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = ROOT_NAME
	folder.Parent = Workspace
	return folder
end

local function makeBlock(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = true
	part.Parent = parent
	return part
end

local function makeWedge(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.Parent = parent
	return part
end

local function makeNeon(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	return makeBlock(parent, size, cframe, color, Enum.Material.Neon)
end

-- ============================================================
-- LIGHTING / ATMOSFER
-- ============================================================

local function setupLighting()
	local lighting = game:GetService("Lighting")
	lighting.Ambient = Color3.fromRGB(70, 74, 88)
	lighting.OutdoorAmbient = Color3.fromRGB(60, 64, 80)
	lighting.Brightness = 2.2
	lighting.ClockTime = 18.4
	lighting.GeographicLatitude = 18
	lighting.ExposureCompensation = 0.15
	lighting.EnvironmentDiffuseScale = 0.4
	lighting.EnvironmentSpecularScale = 0.6

	local atmosphere = lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.15
	atmosphere.Color = Color3.fromRGB(199, 190, 173)
	atmosphere.Decay = Color3.fromRGB(106, 112, 125)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 1.2
	atmosphere.Parent = lighting

	local bloom = lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.55
	bloom.Size = 20
	bloom.Threshold = 1.1
	bloom.Parent = lighting

	local colorCorrection = lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	colorCorrection.Contrast = 0.08
	colorCorrection.Saturation = 0.12
	colorCorrection.TintColor = Color3.fromRGB(255, 249, 240)
	colorCorrection.Parent = lighting

	local sunRays = lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	sunRays.Intensity = 0.08
	sunRays.Spread = 0.6
	sunRays.Parent = lighting
end

-- ============================================================
-- BANGUNAN
-- ============================================================

local function buildFloor(root: Folder): Part
	local size = Config.ARENA.Size
	local thickness = Config.ARENA.FloorThickness
	local floor = makeBlock(
		root,
		Vector3.new(size.X, thickness, size.Z),
		CFrame.new(0, GROUND - thickness / 2, 0),
		PALETTE.floor,
		Enum.Material.Concrete
	)
	floor.Name = "ArenaFloor"

	-- Garis neon di sekeliling lantai, sedikit di atas permukaan.
	local y = GROUND + 0.15
	local lineLength = size.Z / 2 - 4
	for _, cframe in {
		CFrame.new(0, y, size.Z / 2) * CFrame.Angles(0, 0, 0),
		CFrame.new(0, y, -size.Z / 2),
		CFrame.new(size.X / 2, y, 0) * CFrame.Angles(0, math.rad(90), 0),
		CFrame.new(-size.X / 2, y, 0) * CFrame.Angles(0, math.rad(90), 0),
	} do
		makeNeon(root, Vector3.new(lineLength, 0.3, 0.4), cframe, PALETTE.neon)
	end

	return floor
end

local function buildBorder(root: Folder)
	local size = Config.ARENA.Size
	local height = 12
	local thickness = 3
	local y = GROUND + height / 2
	local offsets = {
		{ Vector3.new(size.X / 2 + thickness / 2, y, 0), Vector3.new(thickness, height, size.Z + thickness * 2) },
		{ Vector3.new(-size.X / 2 - thickness / 2, y, 0), Vector3.new(thickness, height, size.Z + thickness * 2) },
		{ Vector3.new(0, y, size.Z / 2 + thickness / 2), Vector3.new(size.X + thickness * 2, height, thickness) },
		{ Vector3.new(0, y, -size.Z / 2 - thickness / 2), Vector3.new(size.X + thickness * 2, height, thickness) },
	}
	for index, entry in offsets do
		local wall = makeBlock(root, entry[2], CFrame.new(entry[1]), PALETTE.border, Enum.Material.Metal)
		wall.Name = `Border{index}`
		wall.Transparency = 0.15
	end
end

local function buildCover(root: Folder)
	local layout = {
		{ Vector3.new(-30, 0, -18), Vector3.new(8, 5, 6), true },
		{ Vector3.new(30, 0, 18), Vector3.new(8, 5, 6), true },
		{ Vector3.new(-14, 0, 32), Vector3.new(10, 3.5, 3), false },
		{ Vector3.new(14, 0, -32), Vector3.new(10, 3.5, 3), false },
		{ Vector3.new(-42, 0, 20), Vector3.new(3, 6, 12), false },
		{ Vector3.new(42, 0, -20), Vector3.new(3, 6, 12), false },
		{ Vector3.new(0, 0, 44), Vector3.new(14, 4, 3), true },
		{ Vector3.new(0, 0, -44), Vector3.new(14, 4, 3), true },
		{ Vector3.new(-52, 0, -42), Vector3.new(6, 8, 6), true },
		{ Vector3.new(52, 0, 42), Vector3.new(6, 8, 6), true },
	}
	for index, entry in layout do
		local pos = entry[1] :: Vector3
		local size = entry[2] :: Vector3
		local accented = entry[3] :: boolean
		local y = GROUND + size.Y / 2

		local block = makeBlock(root, size, CFrame.new(pos + Vector3.new(0, y, 0)), PALETTE.cover, Enum.Material.Concrete)
		block.Name = `Cover{index}`

		if accented then
			-- Garis aksen di puncak cover
			local line = makeNeon(
				root,
				Vector3.new(size.X + 0.2, 0.2, 0.25),
				CFrame.new(pos.x, y + size.Y / 2 + 0.1, pos.z),
				PALETTE.coverAccent
			)
			line.Name = `CoverAccent{index}`
		end
	end
end

local function buildCornerPlatforms(root: Folder)
	local corners = {
		Vector3.new(-58, 0, -58),
		Vector3.new(58, 0, 58),
	}
	for index, base in corners do
		local deckHeight = GROUND + 6
		local platform = makeBlock(
			root,
			Vector3.new(16, 1, 16),
			CFrame.new(base.x, deckHeight, base.z),
			PALETTE.floorAccent,
			Enum.Material.Metal
		)
		platform.Name = `CornerPlatform{index}`

		-- tiang penyangga dari lantai ke platform
		local columnHeight = deckHeight - GROUND
		makeBlock(
			root,
			Vector3.new(1.5, columnHeight, 1.5),
			CFrame.new(base.x + 6, GROUND + columnHeight / 2, base.z + 6),
			PALETTE.border,
			Enum.Material.Metal
		)
		makeBlock(
			root,
			Vector3.new(1.5, columnHeight, 1.5),
			CFrame.new(base.x - 6, GROUND + columnHeight / 2, base.z - 6),
			PALETTE.border,
			Enum.Material.Metal
		)

		-- ramp landai dari lantai ke platform
		local ramp = makeWedge(
			root,
			Vector3.new(6, 1, 18),
			CFrame.new(base.x - 8, GROUND + 3, base.z) * CFrame.Angles(0, 0, math.rad(-25)),
			PALETTE.cover
		)
		ramp.Name = `Ramp{index}`
	end
end

local function buildTower(root: Folder)
	local height = 14
	local column = makeBlock(
		root,
		Vector3.new(10, height, 10),
		CFrame.new(0, GROUND + height / 2, 0),
		PALETTE.tower,
		Enum.Material.Metal
	)
	column.Name = "TowerCore"

	local deckY = GROUND + height
	makeBlock(root, Vector3.new(14, 1, 14), CFrame.new(0, deckY, 0), PALETTE.floorAccent, Enum.Material.Metal).Name = "TowerDeck"

	-- Railing deck
	for _, offset in { Vector3.new(0, 0, 7), Vector3.new(0, 0, -7), Vector3.new(7, 0, 0), Vector3.new(-7, 0, 0) } do
		local vertical = math.abs(offset.Z) > 0
		local railingSize = if vertical then Vector3.new(14, 3, 0.4) else Vector3.new(0.4, 3, 14)
		makeBlock(root, railingSize, CFrame.new(offset + Vector3.new(0, deckY + 2, 0)), PALETTE.cover, Enum.Material.Metal).Transparency = 0.35
	end

	-- Neon ring di atas menara
	for i = 1, 4 do
		local cframe = CFrame.new(0, deckY + 4.2, 0) * CFrame.Angles(0, math.rad(i * 90), 0)
		makeNeon(root, Vector3.new(10, 0.2, 0.2), cframe * CFrame.new(0, 0, 5), PALETTE.neon)
	end

	-- Tangga spiral sederhana: 4 landasan bertingkat
	for step = 1, 4 do
		local stepY = (deckY / 4) * step
		makeBlock(
			root,
			Vector3.new(5, 0.6, 3),
			CFrame.new(-5.5, stepY, -5.5) * CFrame.Angles(0, math.rad(step * 45), 0),
			PALETTE.coverAccent,
			Enum.Material.Metal
		).Name = `TowerStep{step}`
	end
end

local function buildCatwalks(root: Folder)
	local deckY = GROUND + 14
	for index, direction in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		local walk = makeBlock(
			root,
			Vector3.new(28, 0.8, 5),
			CFrame.new(direction * 21 + Vector3.new(0, deckY, 0)),
			PALETTE.floorAccent,
			Enum.Material.Metal
		)
		walk.Name = `Catwalk{index}`

		-- Railing tipis di dua sisi
		for _, side in { Vector3.new(0, 0, 2.4), Vector3.new(0, 0, -2.4) } do
			makeBlock(root, Vector3.new(28, 1.2, 0.3), walk.CFrame * CFrame.new(0, 1, 0) * CFrame.new(side), PALETTE.border, Enum.Material.Metal).Transparency = 0.4
		end
	end
end

local function buildSpawn(root: Folder, position: Vector3, facing: Vector3, color: Color3, name: string)
	local pad = makeBlock(root, Vector3.new(14, 0.6, 14), CFrame.new(position + Vector3.new(0, GROUND + 0.3, 0)), color, Enum.Material.Neon)
	pad.Name = name
	pad.Transparency = 0.35
	pad.CanCollide = false

	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Brightness = 2
	glow.Range = 18
	glow.Parent = pad

	local attachment = Instance.new("Attachment")
	attachment.Name = "SpawnPoint"
	attachment.Parent = pad
end

local function buildDecor(root: Folder)
	-- Pilar lampu di sudut
	for _, pos in { Vector3.new(-66, 0, -66), Vector3.new(66, 0, 66), Vector3.new(-66, 0, 66), Vector3.new(66, 0, -66) } do
		makeBlock(root, Vector3.new(1.2, 22, 1.2), CFrame.new(pos + Vector3.new(0, GROUND + 11, 0)), PALETTE.border, Enum.Material.Metal)
		local lamp = makeNeon(root, Vector3.new(3, 0.8, 3), CFrame.new(pos + Vector3.new(0, GROUND + 22, 0)), PALETTE.neon)
		local light = Instance.new("PointLight")
		light.Color = PALETTE.neon
		light.Brightness = 3
		light.Range = 40
		light.Parent = lamp
	end

	-- Langit-langit "fog" ringan di atas arena tengah
	local centralLight = Instance.new("PointLight")
	centralLight.Brightness = 2.4
	centralLight.Range = 60
	centralLight.Color = Color3.fromRGB(200, 214, 255)
	local holder = makeNeon(root, Vector3.new(2, 2, 2), CFrame.new(0, GROUND + 34, 0), Color3.fromRGB(200, 214, 255))
	holder.Transparency = 0.2
	centralLight.Parent = holder
end

function MapBuilder.build()
	setupLighting()
	local root = ensureRoot()
	local arena = Instance.new("Folder")
	arena.Name = "Static"
	arena.Parent = root

	-- Marker agar DuelService tahu pusat arena
	local origin = Instance.new("Part")
	origin.Name = "ArenaCenter"
	origin.Anchored = true
	origin.CanCollide = false
	origin.Transparency = 1
	origin.Size = Vector3.new(1, 1, 1)
	origin.CFrame = CFrame.new(0, GROUND, 0)
	origin.Parent = root

	buildFloor(arena)
	buildBorder(arena)
	buildCover(arena)
	buildCornerPlatforms(arena)
	buildTower(arena)
	buildCatwalks(arena)
	buildDecor(arena)

	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = root

	buildSpawn(spawns, Vector3.new(0, 0, -60), Vector3.new(0, 0, 0), PALETTE.spawn, "SpawnA")
	buildSpawn(spawns, Vector3.new(0, 0, 60), Vector3.new(0, 0, 0), PALETTE.spawnEnemy, "SpawnB")

	-- Spawn location untuk lobby (di luar arena, di atas platform kecil)
	local lobby = Instance.new("Part")
	lobby.Name = "LobbyFloor"
	lobby.Size = Vector3.new(80, 2, 80)
	lobby.Anchored = true
	lobby.Position = Vector3.new(0, 120, 0)
	lobby.Color = PALETTE.floor
	lobby.Material = Enum.Material.Metal
	lobby.Parent = root

	-- Pagar lobby agar pemain tidak jatuh ke arena saat menunggu.
	local railHeight = 6
	for _, offset in {
		Vector3.new(0, 0, 39),
		Vector3.new(0, 0, -39),
		Vector3.new(39, 0, 0),
		Vector3.new(-39, 0, 0),
	} do
		local vertical = math.abs(offset.Z) > 0
		local railSize = if vertical then Vector3.new(80, railHeight, 1) else Vector3.new(1, railHeight, 80)
		makeBlock(
			root,
			railSize,
			CFrame.new(lobby.Position + offset + Vector3.new(0, railHeight / 2, 0)),
			PALETTE.border,
			Enum.Material.Metal
		).Name = "LobbyRail"
	end

	-- Garis aksen di lantai lobby
	makeNeon(root, Vector3.new(30, 0.2, 0.3), CFrame.new(lobby.Position + Vector3.new(0, 1, 0)), PALETTE.neon)

	return root
end

function MapBuilder.getSpawnCFrames(): { CFrame }
	local root = Workspace:FindFirstChild(ROOT_NAME)
	local spawns = root and root:FindFirstChild("Spawns")
	if not spawns then
		return {}
	end
	local list = {}
	for _, pad in spawns:GetChildren() do
		if pad:IsA("BasePart") then
			local look = if pad.Name == "SpawnA" then Vector3.new(0, 0, -1) else Vector3.new(0, 0, 1)
			table.insert(list, CFrame.lookAt(pad.Position + Vector3.new(0, 4, 0), pad.Position + look))
		end
	end
	return list
end

function MapBuilder.getLobbySpawn(): CFrame
	local root = Workspace:FindFirstChild(ROOT_NAME)
	local lobby = root and root:FindFirstChild("LobbyFloor") :: BasePart?
	if lobby then
		-- LobbyFloor setebal 2, jadi permukaan atasnya di Position.Y + 1.
		return CFrame.new(lobby.Position + Vector3.new(0, 1 + 3, 0))
	end
	return CFrame.new(0, 124, 0)
end

function MapBuilder.destroy()
	local existing = Workspace:FindFirstChild(ROOT_NAME)
	if existing then
		existing:Destroy()
	end
end

return MapBuilder
