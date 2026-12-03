# Prompt para continuar el proyecto «Táctica» (copiar y pegar a tu agente)

---

Vas a continuar un juego táctico por turnos hecho en **Godot 4.5**. Los personajes son de estilo anime y salen todos de un único cuerpo base que esculpió Andres, el dueño del proyecto.

Trabajas en la máquina de Andres. Hablas con él **siempre en español**.

## 1. Prepara el entorno

1. Comprueba qué hay instalado y avisa de lo que falte antes de instalar nada:
   - `git`
   - **Godot 4.5.x estándar** (no .NET): `godot --version` debe dar `4.5.x`. Si no está, descárgalo de https://godotengine.org/download/archive/ (versión 4.5 estable). Si el comando no se llama `godot`, exporta `GODOT=/ruta/al/ejecutable`.
     - En macOS suele estar en `/Applications/Godot.app/Contents/MacOS/Godot`.
   - **Blender 4.x** (probado con 4.0.2): solo hace falta para regenerar la base o la ropa. Usa `blender` o exporta `BLENDER=/ruta`.
   - **Python 3 con Pillow**: `pip install pillow`. Solo hace falta para `tools/make_palettes.py`.
   - **En Windows:** usa Git Bash para los scripts `.sh`.
2. Clona e importa:
   ```
   git clone https://github.com/andresvcc/rpg-master.git
   cd rpg-master
   godot --headless --path . --import
   ```
   La primera importación tarda unos minutos. Puede mostrar avisos, pero no debe dar errores de script.
3. Comprueba que todo funciona:
   - Ejecuta `QUICK=1 godot --headless --path . -s res://tests/run_tests.gd`. Tiene que acabar en `OK (0 fallos)`. En Windows (PowerShell), pon antes `$env:QUICK=1`.
   - Saca la fila de los 12 personajes con `godot --path . -s res://tests/lineup_shot.gd -- lineup.png` y **mírala**.
4. **Lee `CLAUDE.md` entero.** Tiene las reglas de trabajo con Andres, la arquitectura de los personajes, los comandos, el estado y los defectos conocidos. Este prompt es solo el resumen.

## 2. Reglas con Andres (no negociables)

- **Idioma:** español.
- **Avisa antes de empezar:** antes de un trabajo largo, una frase de lo que vas a hacer.
- **Enséñale antes de integrar:** todo cambio visual se enseña con capturas antes de darlo por bueno. Las capturas son de frente, 3/4, perfil, espalda y primer plano, y en movimiento (`Walking_A`, `Running_A`) si afecta a ropa o cuerpo.
  - No exportes ni publiques nada sin su visto bueno.
- **Revísate tú primero, con rigor:**
  - mira tú mismo cada captura antes de enseñarla;
  - busca huecos, piezas que atraviesan el cuerpo, bordes dentados y caras raras;
  - di los defectos que queden, sin maquillarlos.
- **No propongas lo que no puedas terminar.**
- **Estilo:** anime, mono y delicado. Nada de chibi exagerado.
- **Una base común:** el mismo cuerpo para todos. Ropa, armadura, pelo, tocados y armas se intercambian, y sirven para chico, chica y esqueleto.
- **Si hay que decidir algo que cambia el aspecto o el objetivo:** pregúntale y ofrécele 2 o 3 opciones con capturas.

## 3. Cómo está montado (resumen)

- **Lógica (`core/`):** reglas puras y deterministas. Tiene pruebas en `tests/run_tests.gd`.
- **Personajes:**
  - **Base:** `tools/blender/build_base.py` convierte las esculturas `assets_src/base/*.obj` en `assets/base/base_<m|f>.glb`. Hace esto:
    - cabeza al 80%;
    - manos convertidas en esferas;
    - pesos sobre el esqueleto KayKit;
    - cara anime como calcas.
  - **Ropa y tocados:** `tools/blender/build_base_ropa.py` crea `assets/base/ropa_<m|f>.glb`. Son piezas hechas desde la propia malla, así que encajan solas. El material de cada pieza lleva el nombre de un «papel» (tela, metal, pelo…) que el juego colorea.
  - **Para regenerar las dos:** `tools/rebuild_base.sh` (unos 10-15 min).
  - **En el juego:**
    - `game/base_body.gd` viste la base: `dress()` y `from_loadout()`.
    - `game/rest_fit.gd` adapta las animaciones KayKit a sus proporciones.
    - `game/model_actor.gd` es el actor en la batalla.
    - El catálogo de vestuario está en `game/wardrobe.gd`.
- **Para verlo:** `tests/dress_shot.gd`. Ejemplos:
  - `godot --path . -s res://tests/dress_shot.gd -- out.png f mago,arquera Idle fqpb`
  - `CLOSE=1 godot --path . -s res://tests/dress_shot.gd -- cabeza.png m toc_corona+pelo_corto REST fq`

## 4. Qué hacer ahora, en orden

1. Pregúntale a Andres si le convence el último aspecto:
   - los 12 personajes sobre la base, con la cabeza al 80%;
   - los esqueletos sobre la misma base;
   - los 16 tocados a medida.
   
   Enséñale tu `lineup.png` y un primer plano de cabezas. **No sigas con lo grande hasta que responda.**
2. Mientras tanto, arregla los defectos conocidos de `CLAUDE.md`. Para cada uno: captura antes y después, revisión propia y enseñárselo.
   - Esqueletos sin orejas humanas.
   - Falda larga que deja asomar la pierna al andar.
   - Orejas del gorro de oso y ala del tricornio.
   - Bordes dentados.
   - Huecos `espalda`, `hombros` y `adorno` a medida.
   - Encuadre de retratos e iconos.
3. Cuando apruebe el aspecto:
   - Exporta Web, Windows y Mac con `export_presets.cfg` (sale en `../build/`). Hacen falta las plantillas de exportación de Godot 4.5.
   - Comprueba que la versión web carga en un navegador.
   - Entrégale los zips.
4. **Después de cada cambio:**
   - pruebas rápidas en verde;
   - capturas revisadas;
   - commit pequeño con un mensaje claro en español;
   - push a una rama y pull request para que Andres lo vea.

---
