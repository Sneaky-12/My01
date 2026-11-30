--!strict
--[[
	DuelPoint :: Effects (server)
	Efek visual "murah" yang perlu dibuat di server adalah part anchored
	berumur pendek. Efek berat (particle, tracer) dibuat di client agar
	tidak membanjiri jaringan.
]]

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Effects = {}

local function makePart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(part :: any)[key] = value
	end
	return part
end

-- Flash di lokasi kemenangan ronde.
function Effects.celebration(position: Vector3, color: Color3)
	local ring = makePart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2, 2),
		CFrame = CFrame.new(position + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.2,
	})
	ring.Parent = Workspace

	local tween = TweenService:Create(ring, TweenInfo.new(1.1, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.4, 26, 26),
		Transparency = 1,
	})
	tween:Play()
	task.delay(1.2, function()
		ring:Destroy()
	end)
end

-- Efek ledakan kecil untuk kill.
function Effects.killBurst(position: Vector3, color: Color3)
	local sphere = makePart({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(position),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.1,
	})
	sphere.Parent = Workspace

	TweenService:Create(sphere, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(10, 10, 10),
		Transparency = 1,
	}):Play()
	task.delay(0.5, function()
		sphere:Destroy()
	end)
end

-- Garis lintasan peluru (tracer) yang terlihat oleh server & client.
function Effects.tracer(from: Vector3, to: Vector3, color: Color3)
	local distance = (to - from).Magnitude
	if distance < 1 then
		return
	end
	local tracer = makePart({
		Size = Vector3.new(0.12, 0.12, distance),
		CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
	})
	tracer.Parent = Workspace

	TweenService:Create(tracer, TweenInfo.new(0.12, Enum.EasingStyle.Linear), {
		Transparency = 1,
	}):Play()
	task.delay(0.15, function()
		tracer:Destroy()
	end)
end

-- Impact debu saat peluru mengenai dinding.
function Effects.impact(position: Vector3, normal: Vector3)
	local puff = makePart({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.6, 0.6, 0.6),
		CFrame = CFrame.new(position + normal * 0.2),
		Color = Color3.fromRGB(210, 205, 195),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.35,
	})
	puff.Parent = Workspace
	TweenService:Create(puff, TweenInfo.new(0.3), {
		Size = Vector3.new(2.4, 2.4, 2.4),
		Transparency = 1,
	}):Play()
	task.delay(0.35, function()
		puff:Destroy()
	end)
end

return Effects
