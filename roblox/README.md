# Táctica para Roblox

El mismo juego de táctica por turnos, rehecho en Luau para Roblox: los 12 personajes, sus 144
habilidades, los mapas al azar, la IA y el vestuario. La versión de Godot no cambia.

## Abrirlo

1. Descarga [`Tactica.rbxl`](Tactica.rbxl) (botón "Download raw file" en GitHub).
2. En Roblox Studio: **File > Open from File** y elige ese archivo.
3. Pulsa **Play** (F5). No hace falta instalar nada más ni subir ningún recurso.

## Qué probar en Studio antes de publicar

El juego se ha probado en un simulador, **no en Roblox Studio**. Comprueba esto:

- [ ] Sale la pantalla de selección y se ven los 12 personajes.
- [ ] Una partida contra la IA: colocar, mover, lanzar habilidades y terminar el turno.
- [ ] Teclado y ratón: 1 a 0, `-` y `=`, espacio, Q y E, rueda, WASD y clic derecho.
- [ ] El emulador de móvil (Device Emulator): tocar una vez enseña el efecto y dos veces confirma.
- [ ] Dos jugadores: en las opciones de prueba elige servidor y clientes con 2 jugadores, y en ambos "Rival en línea".
- [ ] La ventana **Output** no muestra mensajes en rojo.

Si sale algo en rojo, copia el texto: indica el archivo y la línea que hay que arreglar.

## Publicarlo

1. **File > Publish to Roblox** y crea una experiencia nueva. Déjala privada mientras la pruebas.
2. Para guardar el vestuario entre visitas no hay que hacer nada en el juego publicado. Para probarlo dentro
   de Studio, activa **Enable Studio Access to API Services** en los ajustes de seguridad de la experiencia.
3. Hazla pública desde la web de creadores cuando te guste.

## Modos

| Modo | Qué hace |
|---|---|
| Contra la IA | Tu equipo contra tres personajes al azar |
| Rival en línea | Te empareja con otro jugador que esté buscando **en el mismo servidor** |
| Dos en este dispositivo | Dos personas se turnan en la misma pantalla |
| IA contra IA | Para mirar |

El turno dura 45 segundos. Quien abandona una partida en línea la pierde.

## Diferencias con la versión de Godot

- Los personajes están hechos con piezas de Roblox que imitan los originales. No son las esculturas de
  ZBrush: esas mallas hay que subirlas desde la cuenta de Roblox del dueño del juego.
- Las habilidades usan emojis como iconos y no hay sonido.
- El vestuario no tiene los huecos de cara, espalda, hombros ni adorno.
- La invisibilidad se oculta solo en la pantalla del rival; un tramposo con un cliente modificado podría verla.

## Para programar

```
src/shared/   Reglas, IA, mapas, datos y vestuario (sin objetos de Roblox)
src/server/   Partidas, emparejamiento y guardado. El servidor decide todo
src/client/   Tablero, personajes, efectos e interfaz
pruebas/      Se ejecutan con Lune, sin Roblox
tools/        Exportador desde Godot y dibujo de capturas aproximadas
```

Herramientas: [Rojo](https://rojo.space) 7, [Lune](https://lune-org.github.io/docs) y, para revisar el código, Selene.

```
rojo build -o Tactica.rbxl             # rehacer el archivo tras cambiar el código
rojo serve                             # o sincronizar en vivo con Studio
lune run pruebas/comparar              # el motor da lo mismo que el de Godot (48 partidas)
lune run pruebas/partidas ia           # partida entera con servidor e interfaz simulados
                                       # también: movil, demo, local, linea, abandono
```

`src/shared/Datos.luau` y `pruebas/referencia.json` se generan desde Godot (tarda unos 7 minutos):
`godot --headless --path . -s res://roblox/tools/exportar_desde_godot.gd`. Si cambias personajes o reglas
en `core/`, vuelve a generarlos y lleva el cambio de reglas a `src/shared/Motor.luau`.

Las imágenes de `capturas/` están dibujadas fuera de Roblox con las mismas piezas. En Roblox cambiarán la
luz, las sombras y la letra.
