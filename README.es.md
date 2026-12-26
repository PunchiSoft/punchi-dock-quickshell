# Punchi Dock Quickshell

<p align="center"><img src="assets/icons/punchi-dock-quickshell.svg" width="120" alt="Logotipo de Punchi Dock Quickshell"></p>

<p align="center"><strong>Dock animado, menú de aplicaciones y panel superior opcional para KDE Plasma.</strong></p>

[English](README.md) · [Español](README.es.md)

> [!WARNING]
> **Bajo construcción.**
>
> Punchi Dock Quickshell sigue en desarrollo y todavía no se recomienda
> instalarlo. Ejecuta `./scripts-user/setup.sh`, comprueba que **Check runtime
> and build dependencies** no reporte nada pendiente y elige la opción
> **[3] Try it without installing**: compila este checkout y no instala nada,
> así confirmas primero que el dock funciona en tu sistema.
>
> Fedora 45 (grafo de validación headless en CI más sesión diaria Wayland del
> mantenedor en KDE Plasma 6.8.4, KWin 6.8.4, Qt 6.11.2 y Quickshell 0.2.1,
> comprobado el 2026-12-14) y Fedora 44 (comprobado el 2026-10-20) son los
> entornos principales validados. Arch Linux, CachyOS y Debian 13.7 KDE cuentan
> con validación parcial de compilación y arranque inicial; la validación visual y
> de uso prolongado sigue pendiente. X11 queda fuera de alcance y no hay trabajo
> de soporte previsto. Otras distribuciones y compositores no están validados.
> Todavía no hay versión estable, paquete, compromiso de soporte ni garantía de
> compatibilidad.
>
> [Entornos validados](docs-public/getting-started/compatibility.md) ·
> [Limitaciones conocidas](docs-public/troubleshooting.md#known-limitations)

<p align="center"><img src="assets/demo/dock-magnification.webp" width="880" alt="El dock de Punchi Dock Quickshell ampliando los iconos alrededor del puntero y mostrando vistas previas de ventana en vivo dentro del dock con botón de cierre"></p>

<p align="center"><em>El dock ampliando los iconos alrededor del puntero y desplegando
vistas previas en vivo dentro del dock para lanzadores de una sola ventana en Fedora 45
con KDE Plasma 6.8.4, KWin 6.8.4 y Quickshell 0.2.1 en Wayland. El conjunto de
lanzadores es el del mantenedor, no el predeterminado del primer arranque.</em></p>

Punchi Dock Quickshell combina ampliación animada, lanzadores de aplicaciones
configurables, un menú de aplicaciones a pantalla completa, acciones de contexto
y transporte multimedia de KDE, un panel superior opcional, una ventana de
ajustes y preferencias persistentes. Convive con Plasma mediante scripts de
inicio y restauración reversibles.

Nació de los límites de
[Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered),
el proyecto original y el applet de Plasma en el que se basa. Un applet vive
dentro de un panel de Plasma y hereda la superficie, el borde y el comportamiento
de ventana del anfitrión, así que el dock no puede tener su propia superficie
Wayland, elegir su comportamiento de borde en el compositor ni mantener una vida
e interacción independientes de Plasma. Este proyecto conserva el lenguaje visual,
la ampliación y la respuesta al clic de aquel dock, y reconstruye el lanzamiento,
la activación y el comportamiento del compositor como una aplicación Quickshell
independiente con adaptadores nativos de KDE.

**Se requiere KDE Plasma/KWin.** Punchi Dock Quickshell no es un dock de GNOME,
XFCE, Hyprland ni Wayland genérico. No funcionará en otro escritorio: el asistente
se niega a instalar fuera de KDE Plasma en Wayland, y arrancar una copia instalada
en otro entorno nombra la sesión encontrada y muestra un diálogo del sistema en
lugar de ejecutarse.

**Primera beta, sin publicar.** El árbol declara la versión
**0.2.0-beta.1** para el primer release público; todavía no hay tag ni GitHub
Release. El [registro de cambios](CHANGELOG.md) recoge el release preparado y
mantiene el trabajo nuevo pendiente bajo `Unreleased`.

[Atribución](NOTICE.md) · [Licencia](LICENSE) · [Registro de cambios](CHANGELOG.md) ·
[Seguridad](SECURITY.md) · [Contribuir](CONTRIBUTING.md) · [Soporte](SUPPORT.md)

> [!NOTE]
> **Hecho con cariño, para la comunidad.** Un port nativo del plasmoid [Punchi
> Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered),
> construido para ir más allá de lo que un plasmoid puede hacer en KDE Plasma.
> Algunos dicen que los docks pasaron de moda, como el punchi punchi; solo
> Windows los olvidó, y Linux nunca lo hará.
>
> **¡Linux para todos!**

## Qué hace

- **Aplicaciones y ventanas:** fija y reordena lanzadores descubiertos a través
  de KDE, lanza mediante KService y KIO con activación Wayland, trae al frente una
  ventana existente o minimiza la ventana activa elegible, convierte con el puntero
  un lanzador de una sola ventana en una vista previa dentro del dock, y accede a acciones de escritorio,
  documentos recientes y Lugares de KDE desde el menú de contexto de un lanzador.
  [Leer más](docs-public/features/applications-and-windows.md)
- **Contenedores:** muestra cualquier carpeta local como Grid, List, Detail o Fan,
  con los contenedores integrados Home y Downloads, orden por contenedor,
  navegación por subcarpetas y un contenedor opcional de aplicaciones recientes
  basado en el historial de KDE.
  [Leer más](docs-public/features/containers.md)
- **PunchiMenu:** un menú de aplicaciones a pantalla completa por pantalla con
  búsqueda, orden alfabético/manual/por categorías, desplazamiento continuo, un
  atajo global configurable, fondo con el tema, un dock opcional que permanece
  encima y un balloon de clic derecho con las aplicaciones instaladas y acciones
  del dock.
  [Leer más](docs-public/features/punchimenu.md)
- **Multimedia y estado:** transporte MPRIS para el reproductor correspondiente,
  un elemento Papelera nativo y una insignia en Discover que cuenta
  actualizaciones de PackageKit, fwupd y Flatpak.
  [Leer más](docs-public/features/media-and-updates.md)
- **Panel superior:** una barra opcional en el borde superior con menú Punchi,
  KRunner, una franja pasiva de bandeja StatusNotifier (apps de terceros más el
  notificador de actualizaciones de Discover), un Control Centre (Wi-Fi, Hotspot,
  Modo avión, Bluetooth, accesos rápidos, modo oscuro, brillo, volumen y MPRIS) y
  un Clock Balloon (Dashboard con clima y calendario mensual, medidores de
  Performance, Media con espectro de audio PipeWire en vivo y escritorios
  virtuales horizontales). Puede reservar espacio, ocultarse automáticamente o
  descargarse por completo al desactivarse, mientras Plasma conserva sus paneles,
  su watcher y sus servicios de sesión.
  [Leer más](docs-public/features/top-panel.md)
- **Apariencia y movimiento:** ampliación continua, tooltips con el tema,
  respuesta de dos saltos al lanzar, colocación abajo/izquierda/derecha, un dock
  por pantalla y compatibilidad con movimiento reducido.
  [Leer más](docs-public/features/appearance-and-motion.md)
- **Integración con el escritorio:** ventana de ajustes con cambios pendientes,
  perfiles portables, un interruptor de autostart propiedad de Punchi y un efecto
  de minimizar de KWin cuyos valores originales se restauran.
  [Leer más](docs-public/features/desktop-integration.md)

## Capturas

<p align="center"><img src="assets/demo/top-panel-media.webp" width="820" alt="La píldora central del panel superior y la pestaña Media del Clock Balloon mostrando barras de espectro PipeWire en vivo, progreso ondulado y controles de reproducción"></p>

<p align="center"><em>El panel superior opcional y la pestaña <strong>Media</strong> del
Clock Balloon con espectro de audio PipeWire en vivo y barra de progreso ondulada
(grabación del 15/12/2026 en Fedora 45, KDE Plasma 6.8.4, KWin 6.8.4 y Quickshell 0.2.1
en Wayland).</em></p>

<p align="center">
  <img src="assets/screenshots/top-panel-dashboard.png" width="430" alt="Pestaña Dashboard del Clock Balloon con información de Fedora 45, clima, calendario mensual, System Status y perfil de energía">
  <img src="assets/screenshots/top-panel-control-centre.png" width="280" alt="Control Centre del panel superior con Wi-Fi, Bluetooth, acciones rápidas, modo oscuro, brillo, volumen y tarjeta multimedia MPRIS">
</p>

<p align="center">
  <img src="assets/screenshots/top-panel-performance.png" width="430" alt="Pestaña Performance del Clock Balloon con medidores de CPU, RAM, GPU NVIDIA y disco junto al selector de perfil de energía">
  <img src="assets/screenshots/top-panel-desktops.png" width="430" alt="Pestaña Desktops del Clock Balloon mostrando cuatro escritorios virtuales horizontales con vistas previas del fondo y lista de ventanas">
</p>

<p align="center"><em>Popups del panel superior capturados el 15/12/2026 (Fedora 45,
Plasma 6.8.4 Wayland): Dashboard (nombre de equipo y ciudad difuminados), Control Centre
(SSID Wi-Fi difuminado), Performance y Desktops.</em></p>

<p align="center"><img src="assets/demo/menu-overview.webp" width="880" alt="La cuadrícula de aplicaciones a pantalla completa de PunchiMenu abriéndose sobre el escritorio, desplazándose por filas y filtrando con búsqueda en vivo"></p>

<p align="center"><em>PunchiMenu a pantalla completa abriéndose, desplazándose por las
aplicaciones instaladas y filtrando con búsqueda en vivo (grabación del 15/12/2026 en
Fedora 45; el conjunto de aplicaciones es del mantenedor).</em></p>

<p align="center"><img src="assets/demo/punchimenu-context.webp" width="640" alt="El balloon del icono PunchiMenu del dock con las aplicaciones instaladas, Remove from Dock, Show PunchiMenu y Configure PunchiDock"></p>

<p align="center"><em>El clic derecho sobre el icono Menu abre un balloon con las
aplicaciones instaladas y las acciones del dock (grabación del 13/11/2026 en Fedora 44;
el conjunto de aplicaciones es del mantenedor).</em></p>

<p align="center"><img src="assets/screenshots/dock-window-preview.png" width="760" alt="Dock mostrando una miniatura en vivo de ventana dentro del dock con su botón de cierre"></p>

<p align="center"><img src="assets/screenshots/settings-general.png" width="240" alt="Ajustes generales con tamaño, ampliación, posición y aplicaciones recientes"> <img src="assets/screenshots/recent-applications-grid.png" width="260" alt="Contenedor de aplicaciones recientes mostrado como una cuadrícula de iconos"> <img src="assets/screenshots/fan-view.png" width="110" alt="Contenedor Home en el modo extra Fan"> <img src="assets/screenshots/context-system-settings.png" width="180" alt="Menú nativo de KDE en el elemento System Settings, como el menú de clic derecho de Dolphin"></p>

<p align="center"><em>Vista previa de ventana en vivo dentro del dock (15/12/2026,
Fedora 45 / Plasma 6.8.4) y capturas de ajustes, contenedores y menú contextual nativo
de KDE (11/11/2026, Fedora 44 / Plasma 6.8.2). El fondo de pantalla, el cursor y el tema
de escritorio son del mantenedor; el dock y el panel superior siguen el tema activo de
Plasma.</em></p>

[Más capturas y notas](assets/screenshots/README.md) · [Grabaciones de demostración](assets/demo/README.md).

## Documentación

La documentación publicada vive en [docs-public/](docs-public/README.md). Cada
página de funciones indica si un comportamiento está implementado, en desarrollo,
pendiente de validación o planificado.

| Si quieres… | Lee |
| --- | --- |
| Instalar, ejecutar, detener o desinstalar | [Primeros pasos](docs-public/getting-started/README.md) |
| Comprobar qué hace cada capacidad | [Funciones](docs-public/features/README.md) |
| Cambiar ajustes, modos o perfiles | [Configuración](docs-public/configuration/README.md) |
| Entender el código y el límite con KDE | [Arquitectura](docs-public/architecture/README.md) |
| Compilar, probar y revisar | [Desarrollo](docs-public/development.md) |
| Diagnosticar un arranque fallido o un aviso | [Solución de problemas](docs-public/troubleshooting.md) |
| Consultar el alcance actual | [Hoja de ruta](docs-public/roadmap.md) |
| Preparar una release | [Versionado](docs-public/versioning.md) |

## Inicio rápido

```bash
git clone https://github.com/PunchiSoft/punchi-dock-quickshell.git
cd punchi-dock-quickshell
./scripts-user/setup.sh
```

El asistente comprueba dependencias, compila los componentes nativos y ofrece
instalar el runtime para el usuario actual. Elige **Try it without installing**
para ejecutar desde el checkout sin instalar nada. Plasma sigue en ejecución
durante todo el proceso; el proyecto nunca reemplaza paneles ni servicios de
sesión.

La interfaz del dock incluye catálogos de traducción para español
latinoamericano (`es`), portugués brasileño (`pt_BR`) y alemán (`de`) junto con
las cadenas fuente en inglés, con detección automática y cambio en vivo. El menú
del asistente y el selector de ramas también comparten traducción al español.

Inicia el dock en primer plano con `./scripts-user/start.sh` y vuelve a una
interfaz KDE normal con `./scripts-user/restore-kde.sh`. Las instrucciones
completas, incluida la instalación con CMake y la desinstalación, están en
[Instalar y ejecutar](docs-public/getting-started/install.md).

## Requisitos, RAM y GPU

- **Requisitos de memoria:** **4 GiB mínimo** (acorde al límite de compilación de 1 trabajo por debajo de `4,6 GiB` en `scripts-user/lib/setup-resources.sh` y un pico de hasta `~400–450 MiB` PSS con popups abiertos junto a Plasma Wayland); **8 GiB+ recomendado** para múltiples monitores, vistas previas de ventanas, espectro PipeWire y compilaciones nativas paralelas.
- **Consumo observado en ejecución** (medido con `/proc/<pid>/smaps_rollup` entre `qs`, `punchi-window-state` y el bloqueo en Fedora Wayland): `~232 MiB` PSS totales en arranque en frío y `~282–296 MiB` (`0,29 GiB`) PSS totales tras ~11 horas de uso continuo. Las ventanas, políticas y proveedores del panel superior permanecen descargados cuando **Show top panel** (`topBarEnabled`) está desactivado, el adaptador de sesión KDE se carga bajo demanda solo mientras el panel superior está activo o PunchiMenu está abierto, los popups se cargan bajo demanda y se liberan al cerrarse, las suscripciones de vista previa y fondo de **Desktops** solo se activan con esa pestaña abierta, y `RuntimeMemoryControl` difiere un pase de `malloc_trim(0)` de glibc cuando PunchiMenu y todos los popups del panel superior se cierran o el panel se desactiva.
- **Reparto GPU vs CPU:** Qt Quick renderiza mediante RHI (`OpenGL`/`Vulkan` sobre Wayland EGL, sin respaldo por software), usando transformaciones por hardware (`Scale`/`Translate`/`opacity`) y shaders analíticos de una pasada (`Kirigami.ShadowedRectangle` / `ShadowedTexture`); el cálculo de onda en QML y los proveedores KDE/Wayland (`D-Bus`, `KService`, `PipeWire`, `sysfs`, `punchi-window-state`) corren en CPU. La telemetría NVIDIA (`libnvidia-ml.so.1`) omite GPUs dedicadas suspendidas en `D3cold` sin despertarlas.

## Compatibilidad

Fedora 45 (grafo headless en CI más sesión Wayland diaria en KDE Plasma 6.8.4,
KWin 6.8.4, Qt 6.11.2 y Quickshell 0.2.1) y Fedora 44 son los entornos
validados. Arch Linux (rolling), CachyOS (incluido un reporte de usuario del
2026-12-05 en KDE Plasma 6.8.3 y Quickshell 0.3.2 Wayland) y Debian 13.7 KDE
tienen comprobaciones parciales de compilación y arranque; el uso prolongado y la
inspección visual completa siguen pendientes. Quickshell usa API privadas de Qt,
así que su binario debe coincidir con la versión de Qt con la que se compiló.

Consulta [Compatibilidad](docs-public/getting-started/compatibility.md) para la
matriz validada, qué ejercitó cada fila y los riesgos de dependencias.

## Desarrollo

```bash
cmake --preset dev
cmake --build --preset dev
ctest --preset headless
```

`ctest --preset headless` ejecuta las etiquetas `unit` y `qml` sin sesión gráfica;
GitHub Actions ejecuta `scripts-dev/ci-headless.sh` en Fedora 45. El grafo
completo añade la etiqueta `session`, que necesita una sesión KDE Plasma/KWin
Wayland real. Lee [AGENTS.md](AGENTS.md) para las reglas del proyecto,
[CONTRIBUTING.md](CONTRIBUTING.md) para el flujo de ramas y evidencias, y
[Desarrollo](docs-public/development.md) para la ruta completa.

## Cómo está construido

`shell.qml` compone los módulos superiores habilitados; `modules/` posee cada
superficie, `components/` las primitivas compartidas, `services/` los datos y la
coordinación, y `adapters/kde/` el límite nativo con KDE. Una vista emite
intención, un servicio decide, un adaptador habla con el escritorio y el estado
```mermaid
flowchart TD
    Root["shell.qml"] --> Modules["modules/<br/>dock, topbar, menu, recent, folders, settings"]
    Modules --> Components["components/"]
    Modules --> Services["services/"]
    Services --> Adapters["adapters/kde/"]
    Adapters --> Native["Punchi.Kde y punchi-window-state"]
    Native --> Desktop["KDE Frameworks, KWin, Wayland"]
    Services -. "estado reactivo" .-> Modules
```

El mapa completo y la dirección de dependencias están en
[Arquitectura](docs-public/architecture/overview.md).

El inglés es el idioma fuente. Los catálogos Qt incluidos (`es`, `pt_BR` y `de`)
cubren las cadenas en tiempo de ejecución de QML, JavaScript y C++ nativo, y los
ajustes actualizan las superficies existentes mediante estado reactivo.

## Autoría y asistencia de desarrollo

Punchi Dock Quickshell lo desarrolla PunchiSoft. Se usan agentes de programación
con IA como apoyo para implementación, revisión y documentación. El mantenedor
sigue siendo responsable de todos los cambios, la validación y el contenido
publicado.

## Origen y atribución

La base de este proyecto es [Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered),
el applet de Plasma cuyo dock, modelo de elementos, movimiento e interacción
reconstruye este port con integración de escritorio para KDE/KWin. Por separado,
el repositorio nativo [`plasma-workspace`](https://invent.kde.org/plasma/plasma-workspace)
de KDE se utilizó como referencia de diseño y capacidades específicamente para el
módulo de bandeja y controles rápidos del panel superior (y solo para ese módulo).
Consulta [NOTICE.md](NOTICE.md) para el código, los recursos y la atribución
reutilizados.

## Licencia

GPL-3.0-or-later. Consulta [LICENSE](LICENSE) y [NOTICE.md](NOTICE.md).

Las habilidades de agente bajo [`.agents/skills/`](.agents/skills/README.md) pueden
reutilizarse y adaptarse. Conserva su campo `license`, el aviso de copyright y
cualquier entrada `metadata.source` que nombre el proyecto del que proceden; se
agradece citar este repositorio con el commit del que las tomaste. El catálogo de
habilidades indica las condiciones exactas.
