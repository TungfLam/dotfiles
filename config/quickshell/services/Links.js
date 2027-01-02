function format(kind,systemState,width) {
    const wifi = kind === "wifi"
    const wired = wifi && systemState.wired
    if (wifi ? !wired && systemState.hasWifi === false : systemState.hasBluetooth === false)
        return JSON.stringify({text:""})
    const devices = systemState.connectedNames
    const device = devices[devices.length-1]
    const name = wired ? "Ethernet" : wifi ? (systemState.ssid && systemState.ssid.name) : device
    const enabled = wifi ? systemState.wifi : systemState.bt
    const full = name || (enabled ? "Offline" : "Off")
    const limit = width >= 1680 ? 7 : width >= 1520 ? 5 : width >= 1400 ? 3 : 0
    const chars = Array.from(full)
    const label = !limit || (!wifi && !name) ? "" : chars.length > limit ? chars.slice(0,limit).join("").replace(/\s+$/, "")+".." : full
    const icon = wired ? "󰈀" : wifi ? (name ? "󰤨" : "󰤭") : (name ? "󰂱" : "")
    const escape = value => value.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")
    return JSON.stringify({text:"<span font_desc='JetBrainsMono Nerd Font "+(wifi?"14":"13")+"'>"+icon+"</span>"+(label?"  "+escape(label):""),
        tooltip:escape(wifi || !devices.length ? full + (wifi && name && systemState.online === false ? " · Limited connectivity" : "") : devices.join("\n"))})
}
