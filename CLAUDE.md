# Guía para agentes: Táctica (Godot 4.5) con personajes anime

Léela entera antes de tocar nada. El README cuenta el juego. Esta guía cuenta tres cosas:
- cómo están hechos los personajes;
- cómo se trabaja con Andres, el dueño del proyecto;
- qué queda pendiente.

## Cómo trabajar con Andres (obligatorio)

- **Idioma:** escribe siempre en español.
- **Antes de un trabajo largo:** manda primero una frase corta de lo que vas a hacer.
- **Enséñale antes de integrar:** cualquier cambio visual se le enseña con capturas antes de darlo por bueno. Las capturas son de frente, 3/4, perfil, espalda y de cerca. No se exporta ni se publica nada hasta que diga que le gusta.
- **Revísate tú primero, con rigor.** Muéstrale solo lo que ya está bien, y di claramente los defectos que queden.
- **No propongas lo que no puedas terminar.**
- **Estilo:** anime, mono y delicado. Nada de chibi exagerado.
- **Una base común:** un único cuerpo base para todo. Encima se intercambian ropa, armadura, pelo, tocados y armas, y vale para cualquier género y raza (humanos y esqueletos).

## Requisitos en tu máquina

- **Godot 4.5.x** (estándar, no .NET), con el comando `godot` en el PATH o en la variable `GODOT`.
- **Blender 4.x** (probado con 4.0.2), con `blender` en el PATH o en `BLENDER`. Solo hace falta para regenerar la base y la ropa: los `.glb` ya generados están en el repo.
- **Python 3 con Pillow** (`pip install pillow`). Solo lo usa `tools/make_palettes.py`.
- **En Windows:** usa Git Bash para los `.sh`.

La primera vez, abre el proyecto para que Godot importe los recursos (tarda unos minutos):

```
godot --headless --path . --import
```

## Comandos

| Para qué | Comando |
|---|---|
| Jugar | `godot --path .` (o abrir en el editor y F5) |
| Pruebas rápidas (deben dar `OK (0 fallos)`) | `QUICK=1 godot --headless --path . -s res://tests/run_tests.gd` |
| Pruebas completas (60 partidas IA vs IA, tarda) | `godot --headless --path . -s res://tests/run_tests.gd` |
| Los 12 personajes en fila | `godot --path . -s res://tests/lineup_shot.gd -- /ruta/lineup.png` |
| Base vestida, por conjuntos o piezas sueltas | `godot --path . -s res://tests/dress_shot.gd -- salida.png m caballero,mago Idle fqpb` |
| Captura de combate | `godot --path . -s res://tests/still.gd -- --out=/ruta/carpeta` |
| Regenerar base y ropa | `tools/rebuild_base.sh` (o `m`, `f`, `ropa`) |

Detalles de `dress_shot.gd`:
- Argumentos: género `m` o `f`; conjuntos de `SETS` o piezas unidas con `+`; animación (`Idle`, `Walking_A@0.35`, `REST`...); vistas `f`/`q`/`p`/`b`.
- `CLOSE=1` acerca la cámara a la cabeza y `CLOSE=2` al torso. `NOBODY=1` oculta el cuerpo.
- Ejemplo de piezas sueltas: `toc_corona+pelo_corto+camisa`.

Las capturas necesitan ventana (no `--headless`). En un servidor sin pantalla, usa `xvfb-run -a godot ...`.

## Cómo están hechos los personajes (lo importante)

**1. Base esculpida.** Andres esculpió un chico y una chica en ZBrush: `assets_src/base/male1.obj` y `female.obj`, en pose A. El script `tools/blender/build_base.py` hace todo esto:
- escala la malla a 2,1 unidades de alto;
- localiza las articulaciones cortando la malla;
- reduce la cabeza al 80% (`HEAD=0.8`), que es el tamaño intermedio que pidió Andres;
- cambia las manos por **esferas**, también a petición suya, para que las armas encajen;
- pesa la malla al esqueleto de KayKit y le quita al torso los pesos de brazo que se cuelan;
- dibuja la cara anime como calcas planas proyectadas: ojos, pestañas, cejas, rubor y boca.

Resultado: `assets/base/base_m.glb` y `base_f.glb` (`cuerpo_base_<g>` y `cara_anime_<g>`).

**2. Ropa y tocados a medida.** `tools/blender/build_base_ropa.py` toma la base y crea `assets/base/ropa_<g>.glb`:
- **Ropa:** son copias de zonas del cuerpo, infladas y con grosor, recortadas por planos y con los mismos pesos que la piel. Piezas: camisa, camisa_larga, chaleco, pantalon, botas, guantes, cinturon, peto, brazales, grebas, hombrera_l/r. Las faldas son campanas pesadas a cadera y muslos: falda_corta, falda_larga, faldar.
- **Pelo, yelmo, capucha y gorro de oso:** casquetes alrededor de la cabeza (función `cap`, rayos desde su centro) con el borde recortado.
- **Sombreros:** sólidos de revolución (`lathe`).
- **Coronas, cintas y gafas:** `band`. **Cuernos y astas:** `tube` y `cone`.
- **Calavera y costillas** de los esqueletos: calcas.
- Cada malla lleva un material con nombre de **papel**: tela, tela2, cuero, metal, pelo, adorno, piel_animal, cristal, cuerno, hoja, paja, hueso, hueco, brillo, diente, sombra. El juego los colorea según la paleta.
- Para ver qué piezas existen: `grep -n 'shell("\|cap("\|lathe("\|band("\|merge(' tools/blender/build_base_ropa.py`.

**3. En el juego.**
- `game/base_body.gd`:
  - `dress()` monta cuerpo, cara y piezas sobre el esqueleto de KayKit. Copia las poses de enlace de la piel del cuerpo a la ropa, porque la ropa sale de otra importación del esqueleto.
  - `from_loadout()` traduce el vestuario del catálogo (`game/wardrobe.gd`: SLOTS, ITEMS, DEFAULTS) a piezas de la base. Las tablas son HAIR, TORSO, ARMS, LEGS, HATS, PRESETS, ORIGINAL e IRIS.
  - Las armas son las de KayKit, enganchadas a `handslot.*` (centro de la esfera) y escaladas a 0,72.
- `game/rest_fit.gd`: adapta las animaciones de KayKit a las proporciones de la base. Pone cada hueso a la distancia de reposo de la base, mueve la cadera en proporción y acerca los brazos al cuerpo 30°.
- `game/model_actor.gd`: si `BaseBody.uses_base()` (ahora siempre), usa `_dress_base`. Añade contorno, y escala `BASE_SCALE` = 1,2. La cámara del retrato usa `BASE_BUST_Y`.
- **Esqueletos:** usan la misma base, con piel color hueso (`BaseBody.BONE`), las piezas `calavera_*`, `costillas` y sin pelo.
- El camino antiguo (`_dress` con piezas KayKit, `assets/wardrobe/*`, `bodies.glb` esbeltos) sigue en el código, pero ya no se usa.

**Por qué es así.** Probamos a estilizar los modelos de KayKit (caras, cuerpos más esbeltos), y Andres prefirió su propia base. Los sombreros de KayKit no encajaban con su cabeza. Por eso ahora todo (humanos, esqueletos y tocados) sale de una sola base y una sola cabeza.

## Estado (3-12-2026)

Lo último que se le enseñó a Andres:
- los 12 personajes sobre la base, con la cabeza al 80%;
- los esqueletos sobre la misma base;
- los 16 tocados a medida.

**Aún no ha dicho si le gustan.** Pídele su opinión antes de seguir con lo grande.

Defectos conocidos (arreglarlos es buen primer trabajo):

1. Los esqueletos tienen las orejas humanas de la base. Deberían ocultarse o quitarse para la raza esqueleto, por ejemplo con una variante de la base sin orejas.
2. Con `falda_larga`, la pierna asoma al andar o correr. Hay que dar más peso de pierna a la parte baja o abrir más la campana.
3. El gorro de oso tiene las orejas pequeñas, y el ala del tricornio apenas se levanta.
4. Algunos bordes de ropa salen dentados (bajo de la camisa, hombros del peto).
5. El hueco `ojos` solo cambia el color del iris. Los huecos `espalda`, `hombros` y `adorno` del catálogo aún no tienen versión a medida y no se ven en la base.
6. Iconos y retratos: comprobar que encuadran bien con la cabeza más pequeña.

Pendiente cuando Andres apruebe el aspecto:
- Exportar Web, Windows y Mac (`export_presets.cfg`, salida en `../build/`).
- Comprobar que la versión web carga.
- Pasarle los zips.

## Versión de Roblox

`roblox/` es el mismo juego en Luau (guía en `roblox/README.md`). Si cambias reglas o datos en `core/`, llévalos también
allí y pasa `lune run pruebas/comparar`. Tras tocar `roblox/src`, rehaz `Tactica.rbxl` con `rojo build`.

## Normas de código

- Comentarios y nombres en español, como el resto del proyecto.
- `core/` es lógica pura (portable a un servidor). No metas nodos ahí.
- Tras cambiar reglas o el motor, pasa las pruebas rápidas. Tras cambiar aspecto, haz capturas y revísalas.
- Si una prueba falla, repite solo lo que falló mientras arreglas.
