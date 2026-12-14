--[[
	OcultarAvatares.luau
	Oculta visual y físicamente los avatares humanos de Roblox para todos los
	jugadores (incluyendo reapariciones y reconexiones) en la vista cenital.
]]

local Players = game:GetService("Players")

local OcultarAvatares = {}

function OcultarAvatares.iniciar()
	local conexiones: { RBXScriptConnection } = {}

	local function ocultarInstancia(inst: Instance)
		if inst:IsA("BasePart") or inst:IsA("Decal") then
			(inst :: any).Transparency = 1
			if inst:IsA("BasePart") then
				inst.CanCollide = false
			end
		end
	end

	local function ocultarPersonaje(personaje: Model)
		for _, desc in ipairs(personaje:GetDescendants()) do
			ocultarInstancia(desc)
		end
		table.insert(conexiones, personaje.DescendantAdded:Connect(ocultarInstancia))
		local hum = personaje:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		else
			table.insert(
				conexiones,
				personaje.ChildAdded:Connect(function(hijo)
					if hijo:IsA("Humanoid") then
						hijo.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					end
				end)
			)
		end
	end

	local function observarJugador(player: Player)
		table.insert(conexiones, player.CharacterAdded:Connect(ocultarPersonaje))
		if player.Character then
			ocultarPersonaje(player.Character)
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		observarJugador(player)
	end
	table.insert(conexiones, Players.PlayerAdded:Connect(observarJugador))

	local api = {}

	function api.destruir()
		for _, conn in ipairs(conexiones) do
			conn:Disconnect()
		end
		table.clear(conexiones)
	end

	return api
end

return OcultarAvatares
