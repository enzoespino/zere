# Herramientas y scripts candidatos para Zere

Lista priorizada. **Estado de la verificación:** solo se comprobó por búsqueda que `swww` se llama ahora `awww`, que
`limine-snapper-sync` está en los repos de CachyOS y que existe el wiki de gestores de portapapeles de Hyprland. El
resto (paquete y repo de cada herramienta, mantenimiento en 2026) viene de memoria: antes de integrar, `pacman -Si <paquete>`
o `paru -Si <paquete>`. Esfuerzo: B bajo, M medio, A alto.

## Recomendadas (por orden)
| # | Herramienta | Qué hace / qué cambia | Esfuerzo |
|---|---|---|---|
| 1 | `awww` (antes `swww`) | Fondos con transiciones animadas. Ojo: el binario cambia de nombre (`awww-daemon`, `awww img`). Revisar si Zere usa `swww`. | M |
| 2 | `cliphist` + `wl-clipboard` | Historial del portapapeles (texto e imágenes), panel con Super+V. | B |
| 3 | `grim` + `slurp` | Capturas de región, ventana o monitor por atajo. | B |
| 4 | `satty` | Anotar capturas (flechas, texto, recorte) antes de guardar o copiar. | B |
| 5 | `tesseract` (+ datos spa/eng) | Captura a texto: seleccionas una zona y queda en el portapapeles. | B |
| 6 | `hyprpicker` | Selector de color, copia el hex. | B |
| 7 | `hypridle` + botón caffeine | Apagar pantalla, bloquear, suspender por inactividad; botón para impedirlo. | B |
| 8 | `yazi` | Gestor de archivos en terminal con vistas previas; complementa a Dolphin. | B |
| 9 | `fastfetch` | Info del sistema al abrir el terminal, con tu paleta. | B |
| 10 | `bluetui`, `wiremix` | Bluetooth y mezclador de audio en TUI, desde los paneles de la barra. | B |
| 11 | `libqalculate` (`qalc`) | Calculadora y conversor de unidades en el launcher ("5 km en millas"). | B |
| 12 | `gamemode` + `mangohud` | Perfil de rendimiento y overlay de FPS en juegos (CachyOS ya trae meta de gaming). | B |
| 13 | `snapper` + `btrfs-assistant` + `limine-snapper-sync` | Snapshots btrfs seleccionables en el arranque. Solo si tu instalación es btrfs; probar una restauración antes de fiarse. | M |
| 14 | Perfiles de monitores | Script con 2 monitores: solo uno, extendido, TV. La API Lua de 0.55 hay que comprobarla. | M |
| 15 | Notas rápidas | Popup que añade una línea a `~/notas.md`. | B |

## Más ideas
- **Capturas y vídeo:** `hyprshot` (envoltorio de grim+slurp), `gpu-screen-recorder` (usa NVENC/VAAPI, mejor que `wf-recorder` en NVIDIA+AMD), `swappy`.
- **Luz nocturna:** `hyprsunset` (comprobar con NVIDIA) o `gammastep`/`wlsunset`.
- **Energía:** `power-profiles-daemon` (selector en la barra; en sobremesa importa poco), `wlogout`.
- **Sistema:** `nvtop` (ambas GPUs), `lm_sensors` (ya lo usa Activity), `mission-center`, `hyprpolkitagent` (diálogos de contraseña).
- **Búsqueda:** `fd`, `ripgrep`, `fzf` como base de scripts del launcher; `wtype` para escribir texto/emojis; emoji picker propio.
- **Atajos:** cheatsheet que lee `compositor/zere/binds.lua` y lo muestra en una ventana (hoy está en Ajustes > Shortcuts).
- **Multimedia:** `mpv`, `imv`/`loupe`, `cava`, `yt-dlp`, `mpvpaper` (fondo de vídeo; gasta GPU).
- **Juegos:** modo juego (desactivar blur y animaciones con un atajo; la sintaxis cambió con Lua, comprobar), `goverlay`.
- **Copias de datos:** `restic` o `borg`; los snapshots no protegen de un fallo de disco.
- **Contador de actualizaciones:** `checkupdates` (`pacman-contrib`), ya cubierto por el widget de Updates.
- **No hacen falta:** `hyprlock` (ya hay bloqueo propio), `walker`/`fuzzel`/`rofi` (launcher propio), `waypaper`, `timeshift` (mejor snapper en btrfs).
