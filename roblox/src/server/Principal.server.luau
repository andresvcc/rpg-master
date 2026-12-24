--!strict
-- Arranque del servidor: recibe lo que piden los jugadores, empareja rivales y guarda el vestuario.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Remotos = RS:WaitForChild("Remotos")
local Pedir: RemoteEvent = Remotos:WaitForChild("Pedir")
local Aviso: RemoteEvent = Remotos:WaitForChild("Aviso")
local Tactica = RS:WaitForChild("Tactica")
local Datos = require(Tactica:WaitForChild("Datos"))
local Vestuario = require(Tactica:WaitForChild("Vestuario"))
local Partidas = require(script.Parent.Partidas)

local POR_EQUIPO = 3
local MAX_PETICIONES = 20 -- por segundo y jugador

type Ficha = { partida: any, aspectos: { [string]: any }, cargado: boolean, cambiado: boolean, cuenta: number, desde: number }
local fichas: { [any]: Ficha } = {}
local espera: { jugador: any, equipo: { string } }? = nil

-- El vestuario se guarda entre visitas. En Studio solo funciona si el juego está publicado y
-- con "Enable Studio Access to API Services"; si no, el juego sigue sin guardar.
local almacen: any = nil
pcall(function()
	almacen = DataStoreService:GetDataStore("Vestuario")
end)

local function avisar(jugador: any, que: string, datos: any?)
	if fichas[jugador] then
		Aviso:FireClient(jugador, que, datos)
	end
end

local function entrar(jugador: any)
	if fichas[jugador] then
		return
	end
	local ficha: Ficha = { partida = nil, aspectos = {}, cargado = false, cambiado = false, cuenta = 0, desde = 0 }
	fichas[jugador] = ficha
	local guardado: any = nil
	if almacen then
		local bien, valor = pcall(function()
			return almacen:GetAsync("j" .. jugador.UserId)
		end)
		ficha.cargado = bien -- si falla la lectura no se guarda, para no pisar lo que hubiera
		guardado = if bien and type(valor) == "table" then valor else nil
	end
	for _, clase in Datos.ORDEN do
		if not (ficha.aspectos[clase]) then
			ficha.aspectos[clase] = Vestuario.valido(clase, guardado and guardado[clase])
		end
	end
end

local function guardar(jugador: any)
	local ficha = fichas[jugador]
	if ficha and almacen and ficha.cargado and ficha.cambiado then
		ficha.cambiado = false
		local bien, fallo = pcall(function()
			almacen:SetAsync("j" .. jugador.UserId, ficha.aspectos)
		end)
		if not bien then
			warn("No se pudo guardar el vestuario:", fallo)
		end
	end
end

local function salirDePartida(jugador: any)
	if espera and espera.jugador == jugador then
		espera = nil
	end
	local ficha = fichas[jugador]
	if ficha and ficha.partida then
		local p = ficha.partida
		ficha.partida = nil
		p:abandonar(jugador)
	end
end

local function equipoValido(eq: any): { string }?
	if type(eq) ~= "table" then
		return nil
	end
	local r = {}
	for i = 1, POR_EQUIPO do
		local c = eq[i]
		if type(c) ~= "string" or Datos.CLASES[c] == nil or table.find(r, c) then
			return nil
		end
		r[i] = c
	end
	return r
end

local function equipoAlAzar(): { string }
	local bolsa = table.clone(Datos.ORDEN)
	local r = {}
	for i = 1, POR_EQUIPO do
		r[i] = table.remove(bolsa, math.random(#bolsa))
	end
	return r
end

local function empezar(equipos: { { string } }, jugadores: { any }, mira: any?)
	local deFabrica = {}
	for _, clase in Datos.ORDEN do
		deFabrica[clase] = Vestuario.FABRICA[clase]
	end
	local aspectos = {}
	for e = 1, 2 do
		local j = jugadores[e]
		aspectos[e] = if j then fichas[j].aspectos elseif e == 1 and mira then fichas[mira].aspectos else deFabrica
	end
	local partida = Partidas.nueva(equipos, jugadores, {
		mira = mira, aspectos = aspectos, avisar = avisar,
		alAcabar = function(p)
			for _, ficha in fichas do
				if ficha.partida == p then
					ficha.partida = nil
				end
			end
		end,
	})
	if partida.viva then
		for _, j in partida:publico() do
			fichas[j].partida = partida
		end
	end
end

local PETICION: { [string]: (jugador: any, ficha: Ficha, d: any) -> () } = {}

function PETICION.hola(jugador, ficha)
	avisar(jugador, "aspectos", ficha.aspectos)
end

function PETICION.jugar(jugador, ficha, d)
	if type(d) ~= "table" or type(d.equipos) ~= "table" or ficha.partida then
		return
	end
	local a = equipoValido(d.equipos[1])
	if a == nil then
		return
	end
	if d.modo == "ia" then
		salirDePartida(jugador)
		empezar({ a, equipoAlAzar() }, { jugador, nil })
	elseif d.modo == "demo" then
		salirDePartida(jugador)
		empezar({ a, equipoAlAzar() }, {}, jugador)
	elseif d.modo == "local" then
		local b = equipoValido(d.equipos[2])
		if b then
			salirDePartida(jugador)
			empezar({ a, b }, { jugador, jugador })
		end
	elseif d.modo == "linea" then
		if espera and espera.jugador ~= jugador then
			local otro = espera
			espera = nil
			empezar({ otro.equipo, a }, { otro.jugador, jugador })
		else
			espera = { jugador = jugador, equipo = a }
			avisar(jugador, "esperando")
		end
	end
end

function PETICION.cancelar(jugador)
	if espera and espera.jugador == jugador then
		espera = nil
	end
end

function PETICION.accion(jugador, ficha, d)
	if ficha.partida then
		local motivo = ficha.partida:pedir(jugador, d)
		if motivo then
			avisar(jugador, "rechazada", { motivo = motivo })
		end
	end
end

function PETICION.salir(jugador)
	salirDePartida(jugador)
end

function PETICION.vestir(_, ficha, d)
	if type(d) == "table" and type(d.clase) == "string" and Datos.CLASES[d.clase] then
		ficha.aspectos[d.clase] = Vestuario.valido(d.clase, d.aspecto)
		ficha.cambiado = true
	end
end

Pedir.OnServerEvent:Connect(function(jugador: any, que: any, d: any)
	entrar(jugador)
	local ficha = fichas[jugador]
	local ahora = os.clock()
	if ahora - ficha.desde > 1 then
		ficha.desde, ficha.cuenta = ahora, 0
	end
	ficha.cuenta += 1
	local f = if type(que) == "string" then PETICION[que] else nil
	if f and ficha.cuenta <= MAX_PETICIONES then
		f(jugador, ficha, d)
	end
end)

Players.PlayerRemoving:Connect(function(jugador)
	salirDePartida(jugador)
	guardar(jugador)
	fichas[jugador] = nil
end)

game:BindToClose(function()
	for _, jugador in Players:GetPlayers() do
		guardar(jugador)
	end
end)
