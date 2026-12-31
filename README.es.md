# Punchi Dock Quickshell

<p align="center"><img src="assets/icons/punchi-dock-quickshell.svg" width="120" alt="Logotipo de Punchi Dock Quickshell"></p>

<p align="center"><strong>Dock animado, menú de aplicaciones y panel superior opcional para KDE Plasma.</strong></p>

[English](README.md) · [Español](README.es.md) · [Português (Brasil)](README.pt_BR.md) · [Deutsch](README.de.md)

[Inicio rápido](#inicio-rápido) · [Funciones](#qué-hace) · [PunchiSound](#punchisound) · [Capturas](#capturas) · [Compatibilidad](#compatibilidad)

Punchi funciona junto a **KDE Plasma 6 y KWin en Wayland**. Puedes empezar
solo con el dock y activar después el panel superior, los controles de audio
o el selector circular de ventanas. Plasma conserva sus paneles y servicios.

> [!WARNING]
> **En desarrollo.** Todavía no hay una versión estable. Recomendamos probar
> Punchi sin instalarlo. Requiere una sesión de Plasma en Wayland. X11 y
> otros escritorios quedan fuera del alcance del proyecto.
>
> [Entornos probados](docs-public/getting-started/compatibility.md) · [Limitaciones conocidas](docs-public/troubleshooting.md#known-limitations)

<p align="center"><img src="assets/demo/dock-magnification.webp" width="880" alt="El dock de Punchi Dock Quickshell ampliando los iconos alrededor del puntero y mostrando vistas previas de ventana en vivo dentro del dock con botón de cierre"></p>

<p align="center"><em>El dock ampliando los iconos alrededor del puntero y desplegando
vistas previas en vivo dentro del dock para lanzadores de una sola ventana en Fedora 45
con KDE Plasma 6.8.4, KWin 6.8.4 y Quickshell 0.2.1 en Wayland. El conjunto de
lanzadores es el del mantenedor, no el predeterminado del primer arranque.</em></p>

## Inicio rápido

Necesitas Git para descargar el proyecto y una versión de Quickshell
compatible con la versión de Qt de tu distribución. Abre una terminal
como usuario normal y ejecuta lo siguiente.

```bash
git clone https://github.com/PunchiSoft/punchi-dock-quickshell.git
cd punchi-dock-quickshell
./scripts-user/setup.sh
```

1. Elige **[5] Comprobar dependencias de ejecución y compilación**. Si falta
   algún paquete, consulta la [guía de instalación](docs-public/getting-started/install.md).
2. Elige **[3] Probar sin instalar**. El asistente compila Punchi y abre un
   perfil de prueba separado. Tus preferencias guardadas se conservan.
3. Si decides instalarlo, vuelve al asistente y elige **[1] Instalar o actualizar**.
   La instalación es para tu usuario. **[4] Iniciar el dock** abre Punchi.

Para actualizar el código, usa **[6] Buscar actualizaciones** antes de volver
a ejecutar **[1]**. Con **[7] Desinstalar** puedes conservar tus preferencias.
Consulta [cómo detener Punchi y restaurar KDE](docs-public/features/desktop-integration.md#restoring-the-kde-interface).

**Idiomas.** La interfaz detecta el idioma del sistema y permite cambiar entre
español latinoamericano, inglés, portugués de Brasil y alemán desde
**Configuración → General**. El menú del asistente está en español e inglés.
La ayuda detallada y las guías técnicas están en inglés.

## Qué hace

Para abrir **Configuración**, haz clic derecho en el icono de PunchiMenu
del dock y elige **Configurar PunchiDock**. Usa **Aplicar** para guardar
los cambios sin cerrar la ventana.

| Quiero… | Dónde hacerlo |
| --- | --- |
| Abrir aplicaciones y gestionar ventanas | En el [dock](docs-public/features/applications-and-windows.md), fija y ordena lanzadores, consulta vistas previas en vivo y abre documentos recientes con el clic derecho. Arrastra archivos a una aplicación compatible para abrirlos. |
| Ver mis carpetas sin abrir el gestor de archivos | Añade una carpeta en **Configuración → Elementos**. Elige [Cuadrícula, Lista, Detalle o Abanico](docs-public/features/containers.md) y navega por las subcarpetas. También puedes añadir las aplicaciones recientes. |
| Buscar una aplicación | Abre [PunchiMenu](docs-public/features/punchimenu.md) a pantalla completa, escribe para buscar y organiza las aplicaciones por nombre, categoría u orden manual. Puedes asignarle un atajo global. |
| Adaptar el dock a mis pantallas | En **Configuración → Dock**, elige pantallas, borde inferior o lateral, tamaño, ampliación y visibilidad. También puedes [reducir las animaciones](docs-public/features/appearance-and-motion.md). |
| Cambiar de ventana con Alt+Tab | Activa [Punchi Radial](docs-public/features/desktop-integration.md#punchi-radial-window-switcher) en **Configuración → Ventanas → Selector de ventanas** y pulsa **Aplicar**. KWin conserva el selector al cerrar Punchi. Desactívalo allí para recuperar el anterior. |
| Consultar actualizaciones o controlar la reproducción | El [dock](docs-public/features/media-and-updates.md) muestra actualizaciones en Discover, incluye la papelera y ofrece controles para reproductores compatibles. |
| Guardar mi configuración | Exporta e importa [perfiles con vista previa](docs-public/configuration/profiles.md). En **General** puedes activar el inicio automático con Plasma. |

### Panel superior y centro de control

El panel viene desactivado. En **Configuración → Panel**, activa **Mostrar panel superior**
y pulsa **Aplicar** para acceder a estas funciones.

- **Reloj.** Consulta el clima, el calendario con festivos, el rendimiento del equipo y los perfiles de energía. Cambia de escritorio virtual desde sus vistas previas.
- **Centro de control.** Gestiona Wi-Fi, punto de acceso, modo avión, Bluetooth, brillo y volumen. Fija accesos rápidos y elige qué controles se muestran en el panel.
- **Notificaciones.** Activa **No molestar** desde el panel. Plasma conserva el historial de notificaciones. Si no hay un servidor activo, puedes habilitar el de respaldo de Punchi.
- **Sonido.** Abre el icono de volumen para [elegir dispositivos o ajustar cada aplicación](docs-public/features/top-panel.md#sound-detail-and-volume-indicator).
- **Bandeja.** Elige qué iconos se muestran siempre, cuáles se ocultan y cuáles aparecen al [desplegar el acordeón](docs-public/features/top-panel.md#third-party-tray-strip).

### PunchiSound

<p align="center"><img src="assets/demo/punchisound-presets.webp" width="688" alt="Desplazamiento por las cinco filas visibles de la lista de preajustes de PunchiSound"></p>

[Ver la demostración de preajustes · WebM · 7 s · sin audio](assets/demo/punchisound-presets.webm)

Abre **Reloj → Multimedia**. Elige el reproductor, usa los controles de
reproducción y observa el espectro de audio en tiempo real. Puedes elegir
el diseño clásico o con carátula lateral en **Configuración → Panel → Reloj y resumen**.

1. Activa **PunchiSound** para ajustar la salida de audio actual. El procesamiento viene desactivado. Cambiar de reproductor no cambia la salida.
2. Elige uno de los **14 preajustes** o ajusta las **seis bandas** para crear una curva personalizada.
3. Si quieres añadir un efecto, activa **Modo de sonido**. Elige **Auto, Música, Cine, Juegos, Voz o Noche** y ajusta **Intensidad**. Puedes apagar el modo y seguir usando el ecualizador.

El ecualizador requiere PipeWire y no está disponible en máquinas virtuales.
Si detecta otro ecualizador en conflicto, suspende el procesamiento.

Punchi recuerda los ajustes por salida. Con el ecualizador activo, los cambios de
modo se mezclan durante 40 ms sin reconectar la salida de PipeWire. La
**antisaturación inteligente** limita los picos digitales en los modos de sonido.
El indicador no mide el volumen que llega a tus oídos. En **Configuración → General → Avisos y advertencias** puedes activar o desactivar los avisos de audio que aparecen al usar un modo por primera vez o al superar el 100 % de volumen.

[Más sobre el panel, el reproductor y el audio](docs-public/features/top-panel.md#clock-well--telemetry-balloon)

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

Consulta las guías en inglés en [docs-public/](docs-public/README.md). Cada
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
| Preparar una versión | [Versionado](docs-public/versioning.md) |

**Primera beta, sin publicar.** El árbol declara la versión
**0.2.0-beta.1** para la primera publicación. El [registro de cambios](CHANGELOG.md)
agrupa las novedades pendientes en `Unreleased`.

[Atribución](NOTICE.md) · [Licencia](LICENSE) · [Registro de cambios](CHANGELOG.md) ·
[Seguridad](SECURITY.md) · [Contribuir](CONTRIBUTING.md) · [Soporte](SUPPORT.md)

## Requisitos, RAM y GPU

- **Memoria del equipo.** 4 GiB como mínimo. Recomendamos 8 GiB o más para varias pantallas, vistas previas, espectro de audio o compilación en paralelo.
- **Consumo observado.** En una sesión de Fedora con Wayland, Punchi y sus procesos auxiliares usaron unos 232 MiB de memoria proporcional (PSS) al iniciar y entre 282 y 296 MiB tras 11 horas. El consumo varía según el equipo y las funciones activas.
- **Gráficos y audio.** Qt Quick usa la GPU para dibujar y animar la interfaz. El procesamiento de PunchiSound se ejecuta en la CPU.

## Compatibilidad

Fedora 45 (pruebas automatizadas y uso diario en Wayland con KDE Plasma 6.8.4,
KWin 6.8.4, Qt 6.11.2 y Quickshell 0.2.1) y Fedora 44 son los entornos
validados. Arch Linux (rolling), CachyOS (incluido un reporte de usuario del
2026-12-05 en KDE Plasma 6.8.3 y Quickshell 0.3.2 Wayland) y Debian 13.7 KDE
tienen comprobaciones parciales de compilación y arranque. El uso prolongado y la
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

> [!NOTE]
> **Hecho con cariño, para la comunidad.** Un port nativo del plasmoid [Punchi
> Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered),
> construido para ir más allá de lo que un plasmoid puede hacer en KDE Plasma.
> Algunos dicen que los docks pasaron de moda, como el punchi punchi; solo
> Windows los olvidó, y Linux nunca lo hará.
>
> **¡Linux para todos!**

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
