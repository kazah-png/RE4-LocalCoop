# RE4-LocalCoop

Complemento experimental de Windows para jugar a Resident Evil 4 (2005) con dos ventanas en un PC. [re4net v364](https://github.com/soup-2/re4net/releases/tag/v364) sincroniza la campaña. Este proyecto organiza las ventanas y separa el mando del teclado.

| Ventana | Carpeta | Dispositivo | Función |
| --- | --- | --- | --- |
| Izquierda / arriba | CoopP2 | Teclado y ratón | Anfitrión |
| Derecha / abajo | CoopP1 | Mando XInput | Invitado |

Deja activa la ventana del teclado. El teclado sigue el foco de Windows. La del mando intenta mantener el mando activo en segundo plano. La versión 2 combina el filtro de input-hooks con la desactivación de XInput 1.3 y 1.4 en el proceso del teclado. La separación en los menús de re4net y durante la partida requiere una prueba con mando físico. El proyecto no admite dos teclados independientes.

## Preparación

1. Usa una instalación propia de Steam UHD 1.1.0, Microsoft GameInput y Windows. Inicia el juego una vez, ciérralo y haz una copia de la partida.
2. Junto a Bin32 crea dos copias de esa carpeta llamadas CoopP1 y CoopP2. Instala [re4net](https://www.nexusmods.com/residentevil4/mods/975) en cada copia. Conserva Bin32 sin cambios.
3. Ejecuta cada copia por separado una vez para generar los archivos TOML del mod. Ciérralas antes de instalar el complemento.
4. Instala Zig 0.13.0 o indica su ruta mediante el parámetro `-Zig` de build.ps1. Desde PowerShell en este repositorio ejecuta lo siguiente, ajustando la ruta a tu biblioteca.

```powershell
$env:RE4_GAME_ROOT = 'D:\SteamLibrary\steamapps\common\Resident Evil 4'
.\build.ps1
.\tests\check.ps1
.\install.ps1 -GameRoot $env:RE4_GAME_ROOT
.\RE4.ps1 -Comprobar
.\RE4.ps1
```

### Modos de pantalla

El lanzador detecta tus monitores y su resolución real (sin el escalado de Windows) y coloca cada ventana sin bordes. `-Comprobar` muestra los monitores y la distribución sin abrir el juego.

| Modo | Uso | Resultado en 1920 × 1080 |
| --- | --- | --- |
| `-Modo DosMonitores` | Por defecto si hay dos o más monitores | Cada jugador ocupa un monitor completo. El de la izquierda es el teclado |
| `-Modo Apilada` | Por defecto con un solo monitor (también `-Dividida`) | Pantalla partida arriba y abajo, dos ventanas de 1920 × 540 (32:9) que llenan el monitor |
| `-Modo Lado` | Un monitor, lado a lado | Dos ventanas 16:9 de 960 × 540, centradas en vertical |
| `-Modo Ventana` | El modo antiguo | Dos ventanas de 800 × 600 en el centro |

Opciones extra:

- `-Monitor 1` elige en qué monitor partir la pantalla (0 es el principal; los demás van de izquierda a derecha).
- `-Invertir` intercambia la posición del teclado y del mando.
- `-RespetarBarra` usa solo el área de trabajo, sin tapar la barra de tareas.

El modo Apilada depende del ajuste de pantallas ultrapanorámicas de bio4-fixes (`display.aspect_ratio`), que el lanzador activa. Si ves bandas negras, comprueba que esté en `true` en ambas copias. Espera al arranque de ambas ventanas antes de cerrar la consola. El lanzador escribe la resolución de cada ventana en config.ini justo antes de abrirla, lo restaura al terminar y configura guardados locales en las carpetas de cada jugador. Si el arranque se interrumpe, revisa config.ini.antes-coop en Documentos/My Games/Capcom/RE4.

### Sonido

Las dos copias ejecutan el mismo mundo, así que cada una reproduce su música, sus cinemáticas y los efectos cercanos, y todo se oye dos veces con un pequeño desfase. El lanzador ajusta el volumen de la copia del mando (CoopP1) con los controles de bio4-qol (`audio.volume`):

| Opción | Copia del teclado | Copia del mando |
| --- | --- | --- |
| `-Sonido Separado` (por defecto) | Todo | Solo efectos: sin música ni cinemáticas |
| `-Sonido SoloAnfitrion` | Todo | Silencio |
| `-Sonido Ambos` | Todo | Todo, como antes |

Con unos solos altavoces no se puede separar el sonido por jugador: los efectos de las dos partidas suenan mezclados. Si cada uno usa sus auriculares, ejecuta con `-Sonido Ambos` y asigna cada bio4.exe a una salida distinta en Configuración de Windows → Sistema → Sonido → Mezclador de volumen. En la copia del mando el diálogo del buhonero también queda silenciado en el modo Separado.

## Conexión y prueba

1. En la ventana del teclado selecciona Multiplayer → Host → Partida nueva. La sala puede ser visible para amigos de Steam.
2. En la ventana del mando selecciona Multiplayer → Connect y elige la sala LAN. También puedes probar 127.0.0.1 con el puerto 7777.
3. Al ver 2/2, elige el personaje en Character y vuelve a activar la ventana del teclado. Confirma Start en el anfitrión.
4. Prueba la cruceta en el menú, después el stick y W por separado durante el juego. Cada dispositivo debe controlar solo a su jugador. Comprueba también el uso simultáneo y el regreso desde Alt+Tab. Ver moverse al compañero por la red es normal. Para distinguirlo observa qué cámara o selección de menú responde.
5. Cada copia escribe eventos de diagnóstico en `plugins/local-coop/local-coop.log`. Busca `v2 keyboard ready` en CoopP2 y `v2 pad ready` en CoopP1. Un evento `Background pad input received` confirma una lectura del complemento, sin demostrar que el juego la haya aplicado. No publiques registros, volcados ni partidas.

## Retirada

Cierra ambas copias. Para volver a jugar normalmente inicia el juego desde Steam con Bin32. Para quitar el complemento mueve ambas carpetas plugins/local-coop fuera de plugins. Conserva save y plugins/re4net/saved si quieres mantener el progreso. Revisa las copias bio4-qol.toml.pre-localcoop antes de restaurar ajustes.

Este repositorio solo incluye código propio y documentación. Las dependencias y el juego se obtienen por separado. El proyecto no pertenece a Capcom ni al equipo de re4net.
