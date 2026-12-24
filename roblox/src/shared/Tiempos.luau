--!strict
-- Lo que tarda en verse cada cosa (segundos). El cliente lo usa para animar y el servidor para
-- saber cuándo termina la animación: así la IA espera y el reloj del turno empieza cuando toca.
local Datos = require(script.Parent.Datos)

local Tiempos = {}

Tiempos.TURNO = 45
Tiempos.COLOCAR = 60
Tiempos.PASO = 0.2 -- por casilla al andar
Tiempos.EMPUJE = 0.1 -- por casilla al ser empujado
Tiempos.AVISO_LANZAR = 0.55 -- se enseña el área antes de que actúe un rival
Tiempos.AVISO_MOVER = 0.3
Tiempos.PREPARA = 0.26 -- gesto antes de que salga el golpe
Tiempos.PROYECTIL = 0.3

local FIJOS: { [string]: number } = {
	battle_start = 0.6, turn_start = 0.35, dash = 0.22, teleport = 0.36, damage = 0.16, heal = 0.12, status = 0.05,
	stat = 0.15, bump = 0.3, swap = 0.36, spawn = 0.1, obstacle_damage = 0.08, obstacle_spawn = 0.25,
	obstacle_break = 0.2, blast = 0.15, death = 0.6, ambush = 0.1, execute = 0.05, absorb = 0.1, place = 0,
}
Tiempos.FIJOS = FIJOS

function Tiempos.deEvento(ev: any): number
	if ev.t == "move" then
		return (#ev.path - 1) * Tiempos.PASO
	elseif ev.t == "push" then
		return (#ev.path - 1) * Tiempos.EMPUJE + (if ev.collide then 0.18 else 0)
	elseif ev.t == "obstacle_move" then
		return (#ev.path - 1) * Tiempos.EMPUJE
	elseif ev.t == "cast" then
		return Tiempos.PREPARA + (if Datos.HABILIDADES[ev.ability].fx then Tiempos.PROYECTIL else 0.1)
	end
	return FIJOS[ev.t] or 0
end

function Tiempos.deEventos(eventos: { any }): number
	local s = 0
	for _, ev in eventos do
		s += Tiempos.deEvento(ev)
	end
	return s
end

return Tiempos
