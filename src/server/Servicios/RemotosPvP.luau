--[[
	RemotosPvP.luau
	Crea o recupera de forma controlada todos los RemoteEvents en
	ReplicatedStorage.BacteriasRemotos evitando duplicados.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

local RemotosPvP = {}

export type Remotos = {
	carpeta: Folder,
	RunIniciada: RemoteEvent,
	RunTerminada: RemoteEvent,
	ComprarMejora: RemoteEvent,
	ComprarCepa: RemoteEvent,
	ElegirCepa: RemoteEvent,
	EntradaPvP: RemoteEvent,
	SnapshotPvP: RemoteEvent,
	EstadoPvP: RemoteEvent,
}

local function asegurarCarpeta(nombre: string): Folder
	local existente = ReplicatedStorage:FindFirstChild(nombre)
	if existente and existente:IsA("Folder") then
		return existente
	end
	local carpeta = Instance.new("Folder")
	carpeta.Name = nombre
	carpeta.Parent = ReplicatedStorage
	return carpeta
end

local function asegurarRemoto(carpeta: Folder, nombre: string): RemoteEvent
	local actual = carpeta:FindFirstChild(nombre)
	if actual and actual:IsA("RemoteEvent") then
		return actual
	end
	local remoto = Instance.new("RemoteEvent")
	remoto.Name = nombre
	remoto.Parent = carpeta
	return remoto
end

function RemotosPvP.asegurar(): Remotos
	local carpeta = asegurarCarpeta(PvPConfig.Remotos.Carpeta)
	return {
		carpeta = carpeta,
		RunIniciada = asegurarRemoto(carpeta, "RunIniciada"),
		RunTerminada = asegurarRemoto(carpeta, "RunTerminada"),
		ComprarMejora = asegurarRemoto(carpeta, "ComprarMejora"),
		ComprarCepa = asegurarRemoto(carpeta, "ComprarCepa"),
		ElegirCepa = asegurarRemoto(carpeta, "ElegirCepa"),
		EntradaPvP = asegurarRemoto(carpeta, PvPConfig.Remotos.EntradaPvP),
		SnapshotPvP = asegurarRemoto(carpeta, PvPConfig.Remotos.SnapshotPvP),
		EstadoPvP = asegurarRemoto(carpeta, PvPConfig.Remotos.EstadoPvP),
	}
end

return RemotosPvP
