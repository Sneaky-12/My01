--!strict
--[[
	DuelPoint :: UI Theme (client)
	Token warna, font, dan helper pembuat instance UI. Semua layar HUD
	memakai modul ini agar tampilannya konsisten.

	Desain: dark tactical — panel gelap, aksen kuning, sudut membulat,
	garis tipis. Semua dibuat lewat kode sehingga tidak butuh aset.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DuelPoint.Config)

local Theme = {}

Theme.Colors = Config.COLORS
Theme.Font = Enum.Font.GothamMedium
Theme.FontBold = Enum.Font.GothamBold
Theme.FontBlack = Enum.Font.GothamBlack
Theme.FontMono = Enum.Font.Code
Theme.Corner = UDim.new(0, 10)
Theme.CornerSmall = UDim.new(0, 6)

-- ============================================================
-- BUILDERS
-- ============================================================

function Theme.new(className: string, props: { [string]: any }, children: { Instance }?): Instance
	local instance = Instance.new(className)
	for key, value in props do
		if key == "Parent" then
			continue
		end
		(instance :: any)[key] = value
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

function Theme.panel(props: { [string]: any }): Frame
	local merged = {
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
	}
	for key, value in props do
		merged[key] = value
	end
	local frame = Theme.new("Frame", merged) :: Frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Corner
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Stroke
	stroke.Thickness = 1
	stroke.Transparency = 0.25
	stroke.Parent = frame
	return frame
end

function Theme.label(props: { [string]: any }): TextLabel
	local merged = {
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextColor3 = Theme.Colors.Text,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true,
	}
	for key, value in props do
		merged[key] = value
	end
	return Theme.new("TextLabel", merged) :: TextLabel
end

function Theme.button(props: { [string]: any }): TextButton
	local merged = {
		BackgroundColor3 = Theme.Colors.PanelLight,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Theme.FontBold,
		TextColor3 = Theme.Colors.Text,
		TextSize = 14,
	}
	for key, value in props do
		merged[key] = value
	end
	local button = Theme.new("TextButton", merged) :: TextButton
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.CornerSmall
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Stroke
	stroke.Thickness = 1
	stroke.Parent = button
	return button
end

function Theme.padding(parent: GuiObject, pixels: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, pixels)
	padding.PaddingBottom = UDim.new(0, pixels)
	padding.PaddingLeft = UDim.new(0, pixels)
	padding.PaddingRight = UDim.new(0, pixels)
	padding.Parent = parent
end

function Theme.gradient(parent: GuiObject, colorA: Color3, colorB: Color3, rotation: number?)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(colorA, colorB)
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

function Theme.corner(parent: Instance, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.CornerSmall
	corner.Parent = parent
	return corner
end

function Theme.stroke(parent: Instance, color: Color3?, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Colors.Stroke
	stroke.Transparency = transparency or 0
	stroke.Thickness = 1
	stroke.Parent = parent
	return stroke
end

-- Fungsi umum untuk menerapkan efek hover pada tombol.
function Theme.bindHover(button: TextButton, accent: Color3?)
	local hoverColor = accent or Theme.Colors.Accent
	local stroke = button:FindFirstChildOfClass("UIStroke")
	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = hoverColor
		button.TextColor3 = Color3.fromRGB(24, 24, 28)
		if stroke then
			stroke.Color = hoverColor
		end
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundColor3 = Theme.Colors.PanelLight
		button.TextColor3 = Theme.Colors.Text
		if stroke then
			stroke.Color = Theme.Colors.Stroke
		end
	end)
end

return Theme
