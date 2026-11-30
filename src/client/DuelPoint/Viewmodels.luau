--!strict
--[[
	DuelPoint :: Viewmodels (client)
	Membuat model senjata orang pertama secara prosedural (tanpa aset
	eksternal). Setiap viewmodel adalah Model dengan PrimaryPart "Root"
	yang di-CFrame setiap RenderStepped.

	Nama part yang dipakai Controller:
	  - "Muzzle" : titik api & asap
	  - "Slide"  : bagian yang mundur saat menembak (pistol/rifle)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DuelPoint.Config)

local Viewmodels = {}

export type ViewmodelData = {
	model: Model,
	root: Part,
	muzzle: BasePart?,
	slide: BasePart?,
	parts: { BasePart },
	weaponId: string,
}

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.Metal
	-- Viewmodel harus unanchored agar WeldConstraint benar-benar mengikuti
	-- root yang di-CFrame setiap frame.
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function buildPistol(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Slide", Vector3.new(0.16, 0.22, 0.62), CFrame.new(0, 0.02, 0), main).Parent = root
	part("Grip", Vector3.new(0.14, 0.34, 0.16), CFrame.new(0, -0.22, 0.18) * CFrame.Angles(math.rad(-14), 0, 0), Color3.fromRGB(32, 34, 40)).Parent = root
	part("TriggerGuard", Vector3.new(0.1, 0.05, 0.16), CFrame.new(0, -0.12, 0.02), Color3.fromRGB(24, 26, 30)).Parent = root
	part("Barrel", Vector3.new(0.09, 0.09, 0.2), CFrame.new(0, 0.02, -0.4), Color3.fromRGB(20, 22, 26)).Parent = root
	local sight = part("SightAccent", Vector3.new(0.06, 0.035, 0.05), CFrame.new(0, 0.145, -0.26), accent, Enum.Material.Neon)
	sight.Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.12, 0.12, 0.06), CFrame.new(0, 0.02, -0.52), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
	data.slide = root:FindFirstChild("Slide") :: BasePart?
end

local function buildSMG(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Body", Vector3.new(0.18, 0.26, 0.72), CFrame.new(0, 0.02, 0.02), main).Parent = root
	part("Handle", Vector3.new(0.14, 0.3, 0.16), CFrame.new(0, -0.22, 0.18) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(30, 32, 38)).Parent = root
	part("Stock", Vector3.new(0.12, 0.14, 0.3), CFrame.new(0, 0.04, 0.52), Color3.fromRGB(34, 36, 42)).Parent = root
	part("Magazine", Vector3.new(0.1, 0.3, 0.12), CFrame.new(0, -0.24, -0.08) * CFrame.Angles(math.rad(8), 0, 0), accent).Parent = root
	part("Barrel", Vector3.new(0.1, 0.1, 0.26), CFrame.new(0, 0.02, -0.46), Color3.fromRGB(20, 22, 26)).Parent = root
	part("Rail", Vector3.new(0.08, 0.04, 0.4), CFrame.new(0, 0.17, -0.05), accent, Enum.Material.Neon).Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.14, 0.14, 0.06), CFrame.new(0, 0.02, -0.6), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
end

local function buildRifle(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Body", Vector3.new(0.19, 0.28, 0.92), CFrame.new(0, 0.02, 0.04), main).Parent = root
	part("Handguard", Vector3.new(0.16, 0.2, 0.5), CFrame.new(0, 0.01, -0.6), Color3.fromRGB(30, 33, 40)).Parent = root
	part("Handle", Vector3.new(0.15, 0.32, 0.18), CFrame.new(0, -0.24, 0.24) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(28, 30, 36)).Parent = root
	part("Stock", Vector3.new(0.14, 0.2, 0.4), CFrame.new(0, 0.02, 0.66), Color3.fromRGB(32, 34, 40)).Parent = root
	part("Magazine", Vector3.new(0.12, 0.36, 0.16), CFrame.new(0, -0.28, -0.12) * CFrame.Angles(math.rad(6), 0, 0), Color3.fromRGB(40, 42, 48)).Parent = root
	part("Barrel", Vector3.new(0.1, 0.1, 0.34), CFrame.new(0, 0.01, -0.98), Color3.fromRGB(18, 20, 24)).Parent = root
	part("Scope", Vector3.new(0.1, 0.1, 0.3), CFrame.new(0, 0.2, -0.12), Color3.fromRGB(22, 24, 30)).Parent = root
	part("RailAccent", Vector3.new(0.07, 0.04, 0.6), CFrame.new(0, 0.17, -0.02), accent, Enum.Material.Neon).Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.14, 0.14, 0.06), CFrame.new(0, 0.01, -1.18), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
end

local function buildShotgun(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Body", Vector3.new(0.2, 0.24, 0.7), CFrame.new(0, 0.02, 0.04), main).Parent = root
	part("BarrelTop", Vector3.new(0.12, 0.12, 0.66), CFrame.new(0, 0.11, -0.7), Color3.fromRGB(26, 28, 34)).Parent = root
	part("BarrelBottom", Vector3.new(0.1, 0.1, 0.62), CFrame.new(0, -0.04, -0.7), Color3.fromRGB(22, 24, 30)).Parent = root
	part("Handle", Vector3.new(0.15, 0.32, 0.18), CFrame.new(0, -0.24, 0.22) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(28, 30, 36)).Parent = root
	part("Stock", Vector3.new(0.14, 0.22, 0.42), CFrame.new(0, 0.0, 0.6), Color3.fromRGB(34, 30, 28)).Parent = root
	part("PumpAccent", Vector3.new(0.16, 0.06, 0.3), CFrame.new(0, -0.04, -0.52), accent, Enum.Material.Neon).Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.16, 0.16, 0.06), CFrame.new(0, 0.03, -1.06), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
end

local BUILDERS: { [string]: (ViewmodelData, Color3, Color3) -> () } = {
	Pistol = buildPistol,
	SMG = buildSMG,
	Rifle = buildRifle,
	Shotgun = buildShotgun,
}

-- Model viewmodel dibuat sebagai anak dari kamera. Di Roblox, model yang
-- menjadi anak Camera otomatis mengikuti kamera, sehingga cukup mengatur
-- CFrame part root: part lain di-weld ke root.
function Viewmodels.create(weaponId: string, camera: Camera): ViewmodelData?
	local def = Config.getWeapon(weaponId)
	if not def then
		return nil
	end
	local root = part("Root", Vector3.new(0.2, 0.2, 0.2), camera.CFrame, Color3.new(1, 1, 1))
	root.Transparency = 1
	root.Material = Enum.Material.SmoothPlastic
	local model = Instance.new("Model")
	model.Name = "Viewmodel_" .. weaponId
	model.Parent = camera
	root.Parent = model
	model.PrimaryPart = root

	local data: ViewmodelData = {
		model = model,
		root = root,
		muzzle = nil,
		slide = nil,
		parts = {},
		weaponId = weaponId,
	}

	local builder = BUILDERS[def.ViewModel]
	if builder then
		builder(data, def.Colors.Main, def.Colors.Accent)
	end

	-- Weld semua part ke root agar ikut bergerak saat root di-CFrame.
	local rootCFrame = root.CFrame
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant ~= root then
			local relative = rootCFrame:ToObjectSpace(descendant.CFrame)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = descendant
			weld.Parent = descendant
			descendant.CFrame = rootCFrame * relative
			table.insert(data.parts, descendant)
		end
	end
	return data
end

-- Kilatan muzzle dibuat sebagai bagian dari model (ter-weld) sehingga
-- mengikuti kamera tanpa jitter.
function Viewmodels.attachMuzzleFlash(data: ViewmodelData?, color: Color3): Part?
	if not data or not data.muzzle then
		return nil
	end
	local flash = part("MuzzleFlash", Vector3.new(0.34, 0.34, 0.34), data.muzzle.CFrame, color, Enum.Material.Neon)
	flash.Transparency = 0.15
	flash.Parent = data.model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = data.root
	weld.Part1 = flash
	weld.Parent = flash
	flash.CFrame = data.muzzle.CFrame
	return flash
end

function Viewmodels.destroy(data: ViewmodelData?)
	if data and data.model then
		data.model:Destroy()
	end
end

return Viewmodels
