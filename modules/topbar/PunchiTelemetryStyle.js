// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

function gpuVendorLabel(vendor) {
    const key = String(vendor || "").toLowerCase()
    if (key === "amd")
        return "AMD"
    if (key === "intel")
        return "Intel"
    if (key === "nvidia")
        return "NVIDIA"
    return ""
}

function gpuVendorAccent(vendor, fallbackColor) {
    const key = String(vendor || "").toLowerCase()
    if (key === "amd")
        return "#E01B24"
    if (key === "intel")
        return "#0071C5"
    if (key === "nvidia")
        return "#76B900"
    return fallbackColor
}
