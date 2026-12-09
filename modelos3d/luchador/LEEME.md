# Luchador modular (`luchador_modular.blend`)

Godot importa este `.blend` **directamente**: no hay que exportar nada. Lo editas en Blender, guardas
(Ctrl+S) y, al volver a la ventana de Godot, se reimporta solo (tarda unos segundos porque Godot abre
Blender en segundo plano). El juego lo usa desde `scripts/personajes/catalogo_piezas.gd`.

## Qué necesitas
- **Blender 5.1** (la misma versión con la que se guardó el archivo).
- En Godot: *Editor > Configuración del editor > FileSystem > Import > Blender > Blender Path* →
  la ruta de `blender.exe` (p. ej. `C:/Program Files/Blender Foundation/Blender 5.1/blender.exe`).
  Es una configuración de cada computadora; sin ella Godot no puede abrir el luchador. Quien exporte
  el juego (Android) también necesita Blender instalado.
- No cambies las opciones de importación del `.blend` en Godot sin revisar `luchador_modular.blend.import`:
  tiene activados los colores de vértice (máscara del traje) y desactivados UV, tangentes, LOD y
  modificadores aplicados.

## Qué hay en el archivo (colección `Luchador`)
| Objeto | Qué es |
|---|---|
| `RIG_Luchador` | Esqueleto de 25 huesos (`root`, columna, brazos y piernas `.L/.R`, `capa.1-3`). |
| `Cuerpo` | Cuerpo base (Normal / Mediano, 1.75 m). Un material por región: `M_Piel` (tronco, brazos y cabeza), `M_Piel_Cadera`, `M_Piel_Piernas`, `M_Piel_Pies`. El juego oculta una región cuando una prenda la tapa. |
| `Ojos` | Ojos (`M_Ojos`, `M_Pupila`). |
| `Cabello_*`, `Mascara_*`, `Torso_*`, `Capa_*`, `Pantalon_*`, `Botas_*` | Las piezas intercambiables. |
| `Articulaciones` (oculto) | Datos para el esqueleto proporcional: un triángulo por hueso, en la articulación. No se dibuja en el juego. |

## Reglas para que siga funcionando
- **Nombres**: el juego busca los objetos por nombre (el de los objetos, no el de las mallas).
  Si renombras una pieza, cambia también su `"malla"` en `catalogo_piezas.gd`.
- **Shape keys**: todas las mallas tienen `Flaco`, `Musculoso`, `Gordo`, `Alto` y `Chaparro`
  (más `Basis` = Normal / Mediano). Sin ellas la pieza no sigue al cuerpo. Guarda con todas en 0.
  Editar la `Basis` en Edit Mode mueve también las demás keys (Blender conserva sus diferencias).
- **Esqueleto**: cada malla con modificador *Armature* → `RIG_Luchador`, emparentada al rig, máximo
  4 huesos por vértice. Deja el rig en reposo al guardar (sin pose).
- **Color del traje**: las piezas usan `M_Traje` y el atributo de color `mascara_color` (debe ser el
  color activo). En *Vertex Paint* se pinta: **negro = color principal, rojo = secundario, verde =
  claro, azul = detalle** (el juego decide por canal con umbral 0.5; el azul gana al verde y este al
  rojo). En Blender ves la máscara cruda; los colores reales los elige cada ficha en Godot.
- **Regiones del cuerpo**: para cambiar qué parte se oculta con una prenda, selecciona caras del
  `Cuerpo` y asígnales el material de su región. Qué prenda oculta qué región está en `"oculta"`
  dentro de `catalogo_piezas.gd`.
- **Proporciones del esqueleto**: si cambias cuánto alargan o ensanchan `Alto`, `Chaparro`, etc.,
  mueve también los triángulos de `Articulaciones` en esa shape key para que queden en las
  articulaciones nuevas (Godot lee de ahí cuánto se mueve cada hueso).
- Objetos de trabajo extra (referencias, pruebas) se importan, pero el juego los oculta. Para que ni
  se exporten, bórralos antes de guardar.

## Agregar una pieza nueva
1. Modela la pieza sobre el `Cuerpo` base (todas las keys en 0) con material `M_Traje` (o
   `M_Cabello`) y llámala con el prefijo de su ranura, p. ej. `Mascara_Tigre`.
2. Pesos: emparéntala a `RIG_Luchador` con modificador *Armature* y copia los pesos del `Cuerpo`
   (*Data Transfer* → Vertex Data → Vertex Groups, Nearest Face Interpolated) y aplícalo.
3. Shape keys: agrega un *Surface Deform* ligado al `Cuerpo`; para cada key del cuerpo, ponla en 1,
   usa *Save as Shape Key* en el Surface Deform, renombra la key igual que la del cuerpo y regrésala a 0.
   Al final borra el modificador.
4. Crea el atributo de color `mascara_color` (Point, Color) y píntalo.
5. En Godot, agrega la pieza a su lista en `catalogo_piezas.gd` (nombre visible, `"malla"` y
   `"oculta"`) y su nombre al `@export_enum` correspondiente de `ficha_personaje.gd`
   (el orden de ambas listas debe coincidir).
