// SPDX-FileCopyrightText: 2026 PunchiSoft
// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

// Localized strings for the standalone KWin/WindowSwitcher package (no external
// host catalog or Plasma i18n global dependency).
var CATALOG = {
    en: {
        closeWindow: "Close window",
        minimizedWindow: "Minimized window",
        noOpenWindows: "No open windows",
        switcherName: "Punchi Radial"
    },
    es: {
        closeWindow: "Cerrar ventana",
        minimizedWindow: "Ventana minimizada",
        noOpenWindows: "No hay ventanas abiertas",
        switcherName: "Punchi Radial"
    },
    de: {
        closeWindow: "Fenster schließen",
        minimizedWindow: "Minimiertes Fenster",
        noOpenWindows: "Keine offenen Fenster",
        switcherName: "Punchi Radial"
    },
    pt_BR: {
        closeWindow: "Fechar janela",
        minimizedWindow: "Janela minimizada",
        noOpenWindows: "Nenhuma janela aberta",
        switcherName: "Punchi Radial"
    }
}

function resolveLocale(localeName) {
    var name = String(localeName || "")
    if (name.indexOf("pt_BR") === 0 || name.indexOf("pt-BR") === 0 || name === "pt")
        return "pt_BR"
    if (name.indexOf("es") === 0)
        return "es"
    if (name.indexOf("de") === 0)
        return "de"
    return "en"
}

function text(key, localeName) {
    var lang = resolveLocale(localeName)
    var table = CATALOG[lang] || CATALOG.en
    return table[key] || CATALOG.en[key] || ""
}
