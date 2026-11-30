--!strict
--[[
	DuelPoint :: CameraController (client)
	Recoil kamera, shake saat menerima damage, dan efek FOV. Modul ini
	menulis offset ke workspace.CurrentCamera tanpa mengganggu kontrol
	PlayerModule (kamera dihitung setelah modul ini via RenderStepped).
]]

local Workspace = game:GetService("Workspace")

local CameraController = {}

local recoil = Vector3.zero -- (pitch, yaw, roll) tersimpan dalam radian
local shake = 0
local shakeDecay = 5.5
local flashUntil = 0

local function applyOffsets(dt: number, camera: Camera)
	if recoil.Magnitude < 1e-4 and shake <= 0 then
		return
	end
	-- Offset pitch/yaw diterapkan langsung ke CFrame kamera.
	local pitch = recoil.X
	local yaw = recoil.Y
	local roll = recoil.Z
	if shake > 0 then
		shake = math.max(0, shake - dt * shakeDecay)
		local magnitude = shake * 0.01
		pitch += math.sin(os.clock() * 40) * magnitude * 0.4
		yaw += math.cos(os.clock() * 33) * magnitude * 0.4
		roll += math.sin(os.clock() * 27) * magnitude
	end
	camera.CFrame = camera.CFrame * CFrame.Angles(pitch, yaw, roll)
end

local function decayRecoil(dt: number)
	recoil = recoil:Lerp(Vector3.zero, math.min(1, dt * 10))
	shake = math.max(0, shake - dt * shakeDecay * 0.5)
end

function CameraController.addRecoil(degrees: number)
	recoil += Vector3.new(math.rad(degrees) * 0.55, math.rad(degrees) * 0.12, 0)
end

-- Panggil di RenderStepped SETELAH kamera dihitung PlayerModule.
function CameraController.update(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	applyOffsets(dt, camera)
	decayRecoil(dt)
end

function CameraController.addShake(amount: number)
	shake = math.min(3, shake + amount)
end

function CameraController.ping(color: Color3?)
	-- Sedikit getar saat menerima damage (tujuan: feedback, bukan gangguan).
	shake = math.min(3, shake + 0.8)
end

return CameraController
