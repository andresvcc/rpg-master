--!strict
-- Arranque del cliente: selección de personajes -> combate -> selección...
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Remotos = RS:WaitForChild("Remotos")
local Pedir: RemoteEvent = Remotos:WaitForChild("Pedir")
local Aviso: RemoteEvent = Remotos:WaitForChild("Aviso")
local Combate = require(script.Parent.Combate)
local Seleccion = require(script.Parent.Seleccion)
local Datos = require(RS:WaitForChild("Tactica"):WaitForChild("Datos"))

local gui = Instance.new("ScreenGui")
gui.Name = "Tactica"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- no hacen falta la mochila, la vida ni la lista de jugadores
for _, cual in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.PlayerList } do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(cual, false)
	end)
end

local aspectos: { [string]: any } = {}
local seleccion: any = nil
local combate: any = nil

local function abrirSeleccion()
	if combate then
		combate:destruir()
		combate = nil
	end
	if seleccion then
		seleccion:destruir()
	end
	seleccion = Seleccion.nuevo(gui, {
		jugar = function(modo, equipos)
			Pedir:FireServer("jugar", { modo = modo, equipos = equipos })
		end,
		cancelar = function()
			Pedir:FireServer("cancelar")
		end,
		vestir = function(clase, aspecto)
			Pedir:FireServer("vestir", { clase = clase, aspecto = aspecto })
		end,
	}, aspectos)
end

local RECIBIR: { [string]: (any) -> () } = {}

function RECIBIR.aspectos(d)
	for _, clase in Datos.ORDEN do
		aspectos[clase] = d[clase]
	end
	abrirSeleccion()
end

function RECIBIR.esperando()
	if seleccion then
		seleccion:esperar(true)
	end
end

function RECIBIR.partida(d)
	if seleccion then
		seleccion:destruir()
		seleccion = nil
	end
	if combate then
		combate:destruir()
	end
	combate = Combate.nuevo(d, gui, function(accion)
		Pedir:FireServer("accion", accion)
	end, function()
		Pedir:FireServer("salir")
		abrirSeleccion()
	end)
end

function RECIBIR.eventos(d)
	if combate and combate.datos.numero == d.numero then
		combate:recibir(d.eventos, d.estado, d.limite)
	end
end

function RECIBIR.rechazada(d)
	if combate then
		combate:rechazada(d.motivo)
	end
end

Aviso.OnClientEvent:Connect(function(que: string, d: any)
	local f = RECIBIR[que]
	if f then
		f(d)
	end
end)
Pedir:FireServer("hola")
