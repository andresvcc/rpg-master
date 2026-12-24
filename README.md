# Táctica — prototipo de combate por turnos (Godot 4.5)

Combate táctico en tablero de casillas: puntos de acción (PA) y de movimiento (PM),
alcance y línea de visión, zona de control, iniciativa, colocación inicial, empujes,
estados, obstáculos temporales y cajas que se pueden romper. Ocho personajes propios con
12 habilidades cada uno (ataques en recta, en diagonal y en área; saltos, cargas, intercambios,
empujes, atracciones, muros y apoyo). Mapa de 31x23 casillas generado al azar en cada combate a partir de la semilla (simétrico para los dos bandos, siempre conectado y con pocos obstáculos),
con estanques, bosques, rocas, cajas y barriles, rodeado de bosque (sin islas flotantes).

## Cómo jugar
1. Abre la carpeta con Godot 4.5 (o superior 4.x) y pulsa F5.
2. Elige modo (contra la IA, dos jugadores en el mismo PC, o IA contra IA) y 3 personajes.
3. Colocación: clic en un personaje tuyo y luego en una casilla azul; "¡Listo!" para empezar.
4. En tu turno: clic en una casilla azul para moverte; teclas 1-9, 0, - y = (o botones) para elegir
   habilidad y clic en una casilla naranja para lanzarla. Gris = a distancia pero sin visión.
   Espacio = fin de turno. Clic derecho/Esc = cancelar. Q/E = girar cámara. Rueda = zoom.
   WASD, flechas o arrastrar con el botón central = mover la cámara.

## Reglas
- Cada turno se recuperan PA y PM. El orden lo marca la iniciativa (barra superior).
- Zona de control: salir de una casilla pegada a un enemigo cuesta 1 PM extra.
- Las unidades, rocas, árboles, cajas, zarzas y muros bloquean la visión; los huecos no.
- Todo obstáculo se puede destruir: árbol 20 PV, roca 15, caja 6, barril 4, zarza 6, muro de piedra 9, hielo 7.
  Cualquier ataque de daño puede apuntarlos; Rompemuros (x3) y Flecha explosiva (x2) hacen más daño a obstáculos.
  Empujar a alguien contra un obstáculo también lo daña. Al romperse, la casilla queda libre.
- Cajas y barriles se pueden empujar con cualquier habilidad de empuje (en vez de romperse). Si chocan contra
  alguien le hacen daño (y el barril suele estallar); si caen al agua, se hunden.
- Los barriles explotan al romperse: 8-11 de daño a todo lo que tengan alrededor (y pueden encadenar otros barriles).
- El agua bloquea el paso, pero no la visión.
- Lanzamiento: libre, en recta, en diagonal (la distancia cuenta pasos diagonales) o en recta/diagonal.
- Áreas: círculo, cruz, aspa, cuadrado, anillo, línea, fila perpendicular y cono (orientadas desde el lanzador).
- Estados: Quemado, Enraizado, Marcado, Bastión, Escudo (absorbe daño), Regeneración, Furia (+daño),
  Debilitado (-daño) y Prisa (+PM el próximo turno).
- Empujar contra algo hace 5 de daño por casilla no recorrida (la mitad al que recibe el golpe).
- Gana el equipo que deje al otro sin personajes. Si se superan 50 rondas, gana el que conserve más % de vida.
- Cada turno humano dura 45 s; al agotarse se pasa turno solo.
- Al apuntar se ve el daño o la curación esperados sobre cada objetivo (☠ = lo derriba seguro).

| Personaje | PV | PA | PM | Inic. | Estilo |
|---|---|---|---|---|---|
| Roca (Guardián) | 140 | 10 | 5 | 10 | Cuerpo a cuerpo, cargas y saltos, atrae, se cambia por aliados, muros de piedra, escudos |
| Ascua (Piromante) | 85 | 11 | 5 | 14 | Mucho daño en área (línea, cono, círculo, meteoro), rayo diagonal, teletransporte, intercambio |
| Brisa (Arquera) | 90 | 9 | 7 | 18 | Largo alcance, disparo diagonal, flechas que perforan o explotan, retirada, voltereta, empuje |
| Savia (Druida) | 100 | 10 | 6 | 12 | Curas, escudos y regeneración, raíces, atrae en área, liana para acercarse, zarzas |
| Bruma (Asesina) | 85 | 10 | 7 | 17 | Se vuelve invisible (no la pueden señalar; su ataque desde la sombra hace +50%), aparece a la espalda, remata a los heridos, veneno, marca a su presa |
| Trueno (Monje) | 110 | 10 | 6 | 15 | Combos cuerpo a cuerpo, empujones y cargas, quita PA, saltos, se cura |
| Furia (Berserker) | 135 | 10 | 5 | 9 | Hachazos enormes, robo de vida, remolino, frenesí (más daño pero más frágil), grito de guerra |
| Escarcha (Crióloga) | 90 | 11 | 5 | 13 | Control a distancia: congela PA y PM, paredes y bloques de hielo, lanzas en diagonal |
| Espectro (Francotirador) | 80 | 9 | 5 | 16 | Ballesta de muy largo alcance: +6% de daño por cada casilla más allá de 4, tiro parabólico sin visión, remate, se aparta |
| Hueso (Artificiero) | 105 | 10 | 5 | 11 | Coloca barriles y cajas permanentes, los patea contra el enemigo y los revienta a distancia; bombas y metralla |
| Aurora (Paladina) | 125 | 10 | 5 | 9 | Tanque que cura de cerca, escudos de fe, purifica estados malos, consagra el suelo, se cambia por aliados |
| Jilguero (Juglar) | 90 | 10 | 6 | 15 | Apoyo: da +2 PA (inspirado) o +2 PM a sus aliados, nana que adormece, burla que debilita |

Botón «Rendirse» (arriba a la izquierda, con confirmación): termina el combate y vuelve a la selección.

Estados: quemado y envenenado (daño por turno), helado (−PA), enraizado (−PM), debilitado, marcado, escudo, bastión, furia, regeneración, prisa, inspirado (+PA) e invisible. Purificar quita quemado, envenenado, helado, enraizado, debilitado y marcado.

Todos los números están en `core/data.gd`.

## Estructura
```
core/                 Lógica pura, sin nodos (portable a un servidor)
  data.gd             Personajes, habilidades y mapa (datos JSON-compatibles)
  combat_engine.gd    Estado + reglas. apply(acción) -> eventos. Azar xorshift32 en el estado.
  ai.gd               IA determinista: next_action(motor, unidad)
game/                 Presentación
  battle.gd           Conecta motor y escena; reproduce eventos con animaciones
  board_view.gd       Terreno, agua, bosque del borde, obstáculos, resaltados
  model_actor.gd      Personaje 3D: viste la base, contorno, animaciones, modo fantasma
  base_body.gd        Base anime común: cuerpo, cara, ropa, tocados y armas a medida
  rest_fit.gd         Adapta las animaciones KayKit a las proporciones de la base
  wardrobe.gd         Catálogo de vestuario (huecos, prendas, conjuntos por defecto)
  fx.gd, portrait.gd, ability_icon.gd, badge.gd, hud.gd, select_screen.gd, main.gd
assets/base/          base_m/f.glb (cuerpo + cara) y ropa_m/f.glb (piezas a medida)
assets_src/base/      Esculturas originales (ZBrush, .obj) del chico y la chica
tools/blender/        build_base.py (base) y build_base_ropa.py (ropa y tocados)
tools/rebuild_base.sh Regenera base y ropa con Blender y reimporta en Godot
tests/                run_tests.gd (reglas e IA), lineup_shot.gd, dress_shot.gd, still*.gd (capturas)
docs/PROMPT_AGENTE.md Prompt para que otro agente continúe el proyecto
CLAUDE.md             Reglas de trabajo y arquitectura para agentes
```

### Pensado para el servidor (Colyseus u otro)
El cliente nunca cambia el estado directamente: construye una acción
(`{"type": "move"|"cast"|"end_turn"|"place"|"ready", ...}`), la pasa a `engine.apply()` y
anima los eventos devueltos. En red, la acción se enviaría al servidor, que ejecutaría la misma
lógica (portada a TypeScript) y difundiría los eventos. `to_dict()/from_dict()` serializan el
estado completo a JSON, y el RNG xorshift32 da la misma secuencia en cualquier lenguaje.

## Versión de Roblox
Está en [`roblox/`](roblox/README.md): el archivo `Tactica.rbxl` se abre directamente en Roblox Studio.

## Comandos útiles
```
godot --path .                                                    # jugar
QUICK=1 godot --headless --path . -s res://tests/run_tests.gd     # pruebas rápidas
godot --headless --path . -s res://tests/run_tests.gd             # pruebas completas
godot --path . -s res://tests/lineup_shot.gd -- lineup.png        # los 12 personajes
godot --path . -s res://tests/dress_shot.gd -- out.png m caballero Idle fqpb
tools/rebuild_base.sh                                             # regenerar base y ropa (Blender)
```

## Créditos

Iconos de habilidades: game-icons.net (Lorc, Delapouite y colaboradores), licencia CC BY 3.0.

Cuerpo base de los personajes: esculpido por Andres en ZBrush (`assets_src/base/`). Esqueleto, animaciones y armas: KayKit "Character Pack: Adventurers" y "Character Pack: Skeletons" de Kay Lousberg (kaylousberg.com), licencia CC0. Comparten esqueleto, así que los esqueletos usan las animaciones de los aventureros. Están en `assets/characters/` y se cargan en `game/model_actor.gd`: Roca = Knight, Ascua = Skeleton Mage, Brisa = Rogue, Savia = Mage (textura recoloreada en verde), Bruma = Rogue Hooded (textura recoloreada en morado), Trueno = Skeleton Warrior, Furia = Barbarian, Escarcha = Mage, Espectro = Skeleton Rogue con ballesta, Hueso = Skeleton Minion con hoja y escudo, Aurora = Knight (textura dorada) con mandoble, Jilguero = Rogue (textura azul). Materiales sin filtrado de textura (paletas nítidas), contorno y luz de borde.

Terreno, árboles, rocas, cajas y barriles: KayKit Forest Nature Pack, Dungeon Pack y Block Bits de Kay Lousberg (kaylousberg.com), licencia CC0. Están en `assets/kaykit/`. Del pack de bosque se usan todas las variantes: árboles pequeños en el tablero, los grandes y los secos en el bosque exterior, rocas de varios tamaños, arbustos y hierba.
