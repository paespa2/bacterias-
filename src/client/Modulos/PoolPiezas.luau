--[[
	PoolPiezas.luau
	Pool reutilizable de discos planos (Part cilíndricos) con soporte opcional
	de sprites sobre SurfaceGui definidos en Assets.luau.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("Assets"))

local PoolPiezas = {}

function PoolPiezas.spriteDe(nombre: string): string?
	local id = Assets.Sprites[nombre]
	if not id or id == "" then
		return nil
	end
	if string.find(id, "rbxassetid://", 1, true) then
		return id
	end
	return "rbxassetid://" .. id
end

local function aplicarSprite(p: Part, sprite: string?)
	local gui = p:FindFirstChild("Sprite") :: SurfaceGui?
	if sprite then
		if not gui then
			gui = Instance.new("SurfaceGui")
			gui.Name = "Sprite"
			gui.Face = Enum.NormalId.Right
			gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			gui.CanvasSize = Vector2.new(128, 128)
			gui.LightInfluence = 0
			gui.Parent = p

			local img = Instance.new("ImageLabel")
			img.Name = "Img"
			img.Size = UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.Rotation = Assets.RotacionSprite
			img.Parent = gui
		end
		local img = (gui :: SurfaceGui):FindFirstChild("Img") :: ImageLabel
		img.Image = sprite
		img.ImageColor3 = Color3.new(1, 1, 1);
		(gui :: SurfaceGui).Enabled = true
		p.Transparency = 1
	elseif gui then
		gui.Enabled = false
	end
end

function PoolPiezas.crear(carpetaDestino: Folder)
	local libres: { Part } = {}

	local api = {}

	function api.obtener(
		diametro: number,
		color: Color3,
		transparencia: number?,
		sprite: string?
	): Part
		local p = table.remove(libres)
		if not p then
			p = Instance.new("Part")
			p.Shape = Enum.PartType.Cylinder
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
		end
		p.Size = Vector3.new(0.45, diametro, diametro)
		p.Color = color
		p.Transparency = transparencia or 0
		aplicarSprite(p, sprite)
		p.Parent = carpetaDestino
		return p
	end

	function api.soltar(p: Part?)
		if not p then
			return
		end
		aplicarSprite(p, nil)
		local bb = p:FindFirstChild("EtiquetaPvP")
		if bb then
			bb:Destroy()
		end
		p.Parent = nil
		table.insert(libres, p)
	end

	function api.destruir()
		for i = #libres, 1, -1 do
			libres[i]:Destroy()
			libres[i] = nil
		end
	end

	return api
end

return PoolPiezas
