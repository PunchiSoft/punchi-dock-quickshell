# Punchi Dock Quickshell

<p align="center"><img src="assets/icons/punchi-dock-quickshell.svg" width="120" alt="Logo von Punchi Dock Quickshell"></p>

<p align="center"><strong>Ein animiertes Dock, ein Anwendungsmenü und eine optionale obere Leiste für KDE Plasma.</strong></p>

[English](README.md) · [Español](README.es.md) · [Português (Brasil)](README.pt_BR.md) · [Deutsch](README.de.md)

[Schnellstart](#schnellstart) · [Funktionen](#funktionen) · [PunchiSound](#punchisound) · [Bildschirmfotos](#bildschirmfotos) · [Kompatibilität](#kompatibilität)

Punchi läuft neben **KDE Plasma 6 und KWin unter Wayland**. Beginne mit dem Dock und aktiviere bei Bedarf die obere Leiste, die Audiosteuerung oder den kreisförmigen Fensterwechsler. Die Plasma-Leisten und Sitzungsdienste bleiben erhalten.

> [!NOTE]
> **Mit Liebe für die Community entwickelt.** Punchi führt das Plasma-Widget [Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered) als eigenständige Anwendung weiter. Manche sagen, Docks seien aus der Mode gekommen wie der Punchi-Punchi. Windows hat sie vielleicht vergessen. Linux vergisst sie nie.
>
> **Linux für alle!**

<p align="center"><img src="assets/demo/dock-magnification.webp" width="880" alt="Vergrößerte Symbole und Live-Fenstervorschau mit Schließen-Schaltfläche"></p>

<p align="center"><em>Das Dock vergrößert Symbole unter dem Mauszeiger und zeigt bei Anwendungen mit einem Fenster eine Live-Vorschau. Aufnahme unter Fedora 45 mit Plasma und KWin 6.8.4 sowie Quickshell 0.2.1 auf Wayland. Die angehefteten Anwendungen wurden individuell ausgewählt.</em></p>

> [!WARNING]
> **In Entwicklung.** Es gibt noch keine stabile Version. Wir empfehlen, Punchi zuerst ohne Installation auszuprobieren. Du brauchst eine Plasma-Sitzung unter Wayland. X11 und andere Desktop-Umgebungen werden nicht unterstützt.
>
> [Getestete Umgebungen](docs-public/getting-started/compatibility.md) · [Bekannte Einschränkungen](docs-public/troubleshooting.md#known-limitations)

## Schnellstart

Zum Herunterladen brauchst du Git. Quickshell muss zur Qt-Version deiner Distribution passen. Führe diese Befehle im Terminal mit deinem normalen Benutzerkonto aus.

```bash
git clone https://github.com/PunchiSoft/punchi-dock-quickshell.git
cd punchi-dock-quickshell
./scripts-user/setup.sh
```

Der Einrichtungsassistent zeigt die Menüs auf Englisch oder Spanisch an. Die Nummern sind in beiden Sprachen gleich.

1. Wähle **[5] Check runtime and build dependencies**, um die Abhängigkeiten zu prüfen. Bei fehlenden Paketen hilft die [Installationsanleitung](docs-public/getting-started/install.md).
2. Wähle **[3] Try it without installing**. Der Assistent kompiliert Punchi und startet es mit einem eigenen Testprofil. Deine gespeicherten Einstellungen bleiben erhalten.
3. Für eine Installation im eigenen Konto öffnest du den Assistenten erneut und wählst **[1] Install or update**. Mit **[4] Start the dock** startest du Punchi.

Suche vor einer Aktualisierung mit **[6] Check for updates** nach Änderungen und führe danach **[1]** erneut aus. Bei **[7] Uninstall** kannst du deine Einstellungen behalten. [Punchi beenden und KDE wiederherstellen](docs-public/features/desktop-integration.md#restoring-the-kde-interface)

**Sprachen.** Punchi erkennt die Systemsprache. Unter **Einstellungen → Allgemein → Sprache** kannst du zwischen Deutsch, Englisch, lateinamerikanischem Spanisch und brasilianischem Portugiesisch wechseln. Ausführliche Hilfe und technische Anleitungen sind auf Englisch verfügbar.

## Funktionen

Klicke mit der rechten Maustaste auf das PunchiMenu-Symbol im Dock und wähle **PunchiDock einrichten**. Mit **Anwenden** speicherst du Änderungen, ohne das Fenster zu schließen.

| Was möchtest du tun? | So geht’s |
| --- | --- |
| Anwendungen starten und Fenster verwalten | Hefte Anwendungen ans [Dock](docs-public/features/applications-and-windows.md), ändere ihre Reihenfolge und nutze die Live-Vorschau. Ein Rechtsklick zeigt zuletzt geöffnete Dokumente. Ziehe Dateien auf eine passende Anwendung, um sie zu öffnen. |
| Ordner durchsuchen | Füge unter **Einstellungen → Einträge** einen Ordner hinzu. Wähle [Gitter, Liste, Details oder Fächer](docs-public/features/containers.md) und öffne Unterordner. Auch zuletzt verwendete Anwendungen lassen sich hinzufügen. |
| Anwendungen finden | Öffne [PunchiMenu](docs-public/features/punchimenu.md) im Vollbild und tippe einen Suchbegriff ein. Sortiere nach Name, Kategorie oder von Hand. Du kannst einen globalen Kurzbefehl festlegen. |
| Das Dock an mehrere Bildschirme anpassen | Unter **Einstellungen → Dock** wählst du Bildschirme, unteren oder seitlichen Rand, Größe, Vergrößerung und Sichtbarkeit. Du kannst auch [Animationen reduzieren](docs-public/features/appearance-and-motion.md). |
| Mit Alt+Tab zwischen Fenstern wechseln | Aktiviere [Punchi Radial](docs-public/features/desktop-integration.md#punchi-radial-window-switcher) unter **Einstellungen → Fenster → Fensterwechsler** und klicke auf **Anwenden**. KWin behält den Stil nach dem Beenden von Punchi bei. Deaktiviere ihn dort, um zum vorherigen Stil zurückzukehren. |
| Aktualisierungen und Wiedergabe im Blick behalten | Das [Dock](docs-public/features/media-and-updates.md) zeigt die Anzahl der Aktualisierungen in Discover, enthält den Papierkorb und steuert kompatible Mediaplayer. |
| Einstellungen sichern | Exportiere und importiere [Profile mit Vorschau](docs-public/configuration/profiles.md). Unter **Allgemein** kannst du Punchi automatisch mit Plasma starten lassen. |

### Obere Leiste und Kontrollzentrum

Die obere Leiste ist anfangs ausgeschaltet. Aktiviere unter **Einstellungen → Leiste** die Option **Obere Leiste anzeigen** und klicke auf **Anwenden**.

- **Uhr.** Sieh dir Wetter, Kalender mit Feiertagen, Systemleistung und Energieprofile an. Wechsle über die Vorschau zwischen virtuellen Arbeitsflächen.
- **Kontrollzentrum.** Verwalte WLAN, Hotspot, Flugmodus, Bluetooth, Helligkeit und Lautstärke. Hefte Schnellzugriffe an und wähle die sichtbaren Bedienelemente.
- **Benachrichtigungen.** Schalte **Nicht stören** über die Leiste ein. Plasma verwaltet den Verlauf. Wenn kein Benachrichtigungsdienst läuft, kannst du den Ersatzdienst von Punchi aktivieren.
- **Audio.** Über das Lautstärkesymbol kannst du [Geräte auswählen und die Lautstärke je Anwendung ändern](docs-public/features/top-panel.md#sound-detail-and-volume-indicator).
- **Systemabschnitt.** Lege fest, welche Symbole immer sichtbar oder verborgen sind und welche [beim Aufklappen erscheinen](docs-public/features/top-panel.md#third-party-tray-strip).

### PunchiSound

<p align="center"><img src="assets/demo/punchisound-presets.webp" width="688" alt="Durch die fünf sichtbaren Zeilen der PunchiSound-Voreinstellungen in der spanischen Oberfläche scrollen"></p>

[Demo der Voreinstellungen ansehen · WebM · 7 s · ohne Ton](assets/demo/punchisound-presets.webm)

Öffne **Uhr → Medien**. Wähle einen Player, steuere die Wiedergabe und beobachte das Audiospektrum in Echtzeit. Unter **Einstellungen → Leiste → Uhr & Übersicht** wählst du die klassische Ansicht oder ein seitliches Albumcover.

1. Aktiviere **PunchiSound** für die aktuelle Audioausgabe. Die Verarbeitung ist anfangs ausgeschaltet. Ein Wechsel des Players ändert die Ausgabe nicht.
2. Wähle eine der **14 Voreinstellungen** oder passe die **sechs Frequenzbänder** für eine eigene Kurve an.
3. Aktiviere bei Bedarf den **Klangmodus**. Wähle **Auto, Musik, Kino, Spiele, Sprache oder Nacht** und passe die **Intensität** an. Wenn du den Modus ausschaltest, bleibt der Equalizer aktiv.

Der Equalizer benötigt PipeWire und ist in virtuellen Maschinen nicht verfügbar. Bei einem Konflikt mit einem anderen Equalizer pausiert Punchi die Verarbeitung.

Punchi speichert die Einstellungen pro Ausgabe. Bei aktivem Equalizer blendet Punchi in 40 ms zwischen den Modi über und hält die PipeWire-Verbindung aufrecht. Der **intelligente Übersteuerungsschutz** begrenzt digitale Spitzenpegel in den Klangmodi. Die Anzeige misst nicht die Lautstärke an deinen Ohren. Unter **Einstellungen → Allgemein → Hinweise und Warnungen** steuerst du die Hinweise beim ersten Aktivieren eines Modus und beim Überschreiten von 100 % Lautstärke.

[Mehr zu Leiste, Mediaplayer und Audio](docs-public/features/top-panel.md#clock-well--telemetry-balloon)

## Bildschirmfotos

<p align="center"><img src="assets/demo/top-panel-media.webp" width="820" alt="Medienansicht mit PipeWire-Spektrum, Fortschrittsanzeige und Wiedergabesteuerung"></p>

<p align="center"><em>Medienansicht mit Live-Spektrum und wellenförmiger Fortschrittsanzeige. Aufnahme vom 15.12.2026 unter Fedora 45 mit Plasma und KWin 6.8.4 sowie Quickshell 0.2.1 auf Wayland.</em></p>

<p align="center">
  <img src="assets/screenshots/top-panel-dashboard.png" width="430" alt="Übersicht mit Wetter, Kalender, Systemstatus und Energieprofil">
  <img src="assets/screenshots/top-panel-control-centre.png" width="280" alt="Kontrollzentrum mit WLAN, Bluetooth, Helligkeit, Lautstärke und Medien">
</p>

<p align="center">
  <img src="assets/screenshots/top-panel-performance.png" width="430" alt="Auslastung von CPU, RAM, NVIDIA-Grafikkarte und Datenträger">
  <img src="assets/screenshots/top-panel-desktops.png" width="430" alt="Vier virtuelle Arbeitsflächen mit Vorschaubildern und Fensterliste">
</p>

<p align="center"><em>Übersicht, Kontrollzentrum, Leistung und Arbeitsflächen unter Fedora 45 mit Plasma 6.8.4 auf Wayland am 15.12.2026. Rechnername, Ort und WLAN-Name sind unkenntlich gemacht.</em></p>

<p align="center"><img src="assets/demo/menu-overview.webp" width="880" alt="Vollbildansicht von PunchiMenu mit Suche und Anwendungsgitter"></p>

<p align="center"><em>Durch installierte Anwendungen blättern und die Liste während der Eingabe filtern. Aufnahme vom 15.12.2026 unter Fedora 45 mit individuell ausgewählten Anwendungen.</em></p>

<p align="center"><img src="assets/demo/punchimenu-context.webp" width="640" alt="Kontextmenü von PunchiMenu mit Anwendungen und Dock-Aktionen"></p>

<p align="center"><em>Ein Rechtsklick auf das Menüsymbol zeigt installierte Anwendungen und Dock-Aktionen. Aufnahme vom 13.11.2026 unter Fedora 44.</em></p>

<p align="center"><img src="assets/screenshots/dock-window-preview.png" width="760" alt="Live-Vorschau eines Fensters mit Schließen-Schaltfläche im Dock"></p>

<p align="center"><img src="assets/screenshots/settings-general.png" width="240" alt="Einstellungen für Größe, Vergrößerung und Position"> <img src="assets/screenshots/recent-applications-grid.png" width="260" alt="Zuletzt verwendete Anwendungen im Gitter"> <img src="assets/screenshots/fan-view.png" width="110" alt="Persönlicher Ordner in der Fächeransicht"> <img src="assets/screenshots/context-system-settings.png" width="180" alt="KDE-Kontextmenü des Symbols für die Systemeinstellungen"></p>

<p align="center"><em>Fenstervorschau vom 15.12.2026 unter Fedora 45 mit Plasma 6.8.4. Einstellungen, Ordner und KDE-Kontextmenü vom 11.11.2026 unter Fedora 44 mit Plasma 6.8.2. Dock und Leiste übernehmen das aktive Plasma-Design.</em></p>

[Weitere Bildschirmfotos und Hinweise](assets/screenshots/README.md) · [Demoaufnahmen](assets/demo/README.md)

## Dokumentation

Die [Dokumentation](docs-public/README.md) ist auf Englisch. Die Funktionsseiten unterscheiden zwischen implementierten Funktionen, laufender Entwicklung, ausstehenden Prüfungen und geplanten Erweiterungen.

| Thema | Anleitung |
| --- | --- |
| Installieren, starten, beenden und deinstallieren | [Erste Schritte](docs-public/getting-started/README.md) |
| Funktionsumfang | [Funktionen](docs-public/features/README.md) |
| Einstellungen, Modi und Profile | [Konfiguration](docs-public/configuration/README.md) |
| Aufbau und KDE-Integration | [Architektur](docs-public/architecture/README.md) |
| Kompilieren, testen und prüfen | [Entwicklung](docs-public/development.md) |
| Startprobleme und Warnungen | [Fehlerbehebung](docs-public/troubleshooting.md) |
| Geplante Funktionen | [Roadmap](docs-public/roadmap.md) |
| Veröffentlichung vorbereiten | [Versionierung](docs-public/versioning.md) |

**Erste Beta, noch unveröffentlicht.** Die vorgesehene Version ist **0.2.0-beta.1**. Es gibt noch keinen Tag und keine GitHub-Veröffentlichung. Im [Änderungsprotokoll](CHANGELOG.md) stehen neue Änderungen unter `Unreleased`.

[Quellen](NOTICE.md) · [Lizenz](LICENSE) · [Änderungen](CHANGELOG.md) · [Sicherheit](SECURITY.md) · [Mitwirken](CONTRIBUTING.md) · [Hilfe](SUPPORT.md)

## Systemanforderungen, RAM und GPU

- **Arbeitsspeicher.** Mindestens 4 GiB. Für mehrere Bildschirme, Live-Vorschauen, das Audiospektrum oder paralleles Kompilieren empfehlen wir 8 GiB oder mehr.
- **Gemessener Verbrauch.** In einer Fedora-Wayland-Sitzung belegten Punchi und seine Hilfsprozesse beim Start anteilig rund 232 MiB (PSS), nach 11 Stunden 282–296 MiB. Der Verbrauch hängt von der Hardware und den aktiven Funktionen ab.
- **Grafik und Audio.** Qt Quick nutzt die GPU für Darstellung und Animationen. PunchiSound verarbeitet Audio auf der CPU.

## Kompatibilität

Getestet wurden Fedora 44 und Fedora 45. Unter Fedora 45 liefen automatisierte Tests ohne grafische Sitzung und der tägliche Einsatz unter Wayland mit KDE Plasma 6.8.4, KWin 6.8.4, Qt 6.11.2 und Quickshell 0.2.1. Für Arch Linux, CachyOS und Debian 13.7 KDE liegen teilweise Prüfungen von Kompilierung und Start vor. Langzeittests und eine vollständige Sichtprüfung stehen dort noch aus.

Quickshell verwendet private Qt-Schnittstellen. Die installierte Qt-Version muss zu der Version passen, mit der Quickshell kompiliert wurde. Details findest du in der [Kompatibilitätsübersicht](docs-public/getting-started/compatibility.md).

## Entwicklung

```bash
cmake --preset dev
cmake --build --preset dev
ctest --preset headless
```

`ctest --preset headless` führt die Tests mit den Kennzeichnungen `unit` und `qml` ohne grafische Sitzung aus. GitHub Actions verwendet dafür `scripts-dev/ci-headless.sh` unter Fedora 45. Für die vollständige Testsuite einschließlich `session` brauchst du eine laufende KDE-Plasma-Sitzung mit KWin unter Wayland.

[Projektregeln](AGENTS.md) · [Branches und Prüfnachweise](CONTRIBUTING.md) · [Entwicklungsanleitung](docs-public/development.md)

## Aufbau

`shell.qml` lädt die aktivierten Module. Die Oberflächen liegen in `modules/`, gemeinsam genutzte Elemente in `components/`. Die Dienste in `services/` koordinieren Daten und Aktionen. Die Adapter in `adapters/kde/` kommunizieren mit dem Desktop und geben Zustandsänderungen an die Oberfläche zurück.

```mermaid
flowchart TD
    Root["shell.qml"] --> Modules["modules/<br/>dock, topbar, menu, recent, folders, settings"]
    Modules --> Components["components/"]
    Modules --> Services["services/"]
    Services --> Adapters["adapters/kde/"]
    Adapters --> Native["Punchi.Kde und punchi-window-state"]
    Native --> Desktop["KDE Frameworks, KWin, Wayland"]
    Services -. "reaktiver Zustand" .-> Modules
```

[Architektur und Abhängigkeiten](docs-public/architecture/overview.md)

Die Ausgangssprache ist Englisch. Die Qt-Kataloge für `es`, `pt_BR` und `de` übersetzen die Texte aus QML, JavaScript und C++. Änderungen an den Einstellungen wirken sich direkt auf die geöffneten Oberflächen aus.

## Entwicklung und Unterstützung

PunchiSoft entwickelt Punchi Dock Quickshell mit Unterstützung von KI-Agenten bei Programmierung, Prüfung und Dokumentation. Die Verantwortung für Änderungen, Tests und veröffentlichte Inhalte bleibt beim Projektbetreuer.

## Herkunft und Quellen

[Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered) ist die Grundlage für Dock, Einträge, Animationen und Bedienung. Diese Umsetzung integriert sie in KDE und KWin. Das KDE-Projekt [`plasma-workspace`](https://invent.kde.org/plasma/plasma-workspace) diente ausschließlich für den Systemabschnitt und die Schnellsteuerung der oberen Leiste als gestalterische und funktionale Referenz. [NOTICE.md](NOTICE.md) nennt übernommene Inhalte und ihre Quellen.

## Lizenz

GPL-3.0-or-later. Siehe [LICENSE](LICENSE) und [NOTICE.md](NOTICE.md).

Die Anleitungen für KI-Agenten unter [`.agents/skills/`](.agents/skills/README.md) dürfen weiterverwendet und angepasst werden. Behalte das Feld `license`, den Urheberrechtshinweis und vorhandene Herkunftsangaben in `metadata.source` bei. Über einen Verweis auf dieses Repository und den verwendeten Commit freuen wir uns. Die genauen Bedingungen stehen im Katalog.
