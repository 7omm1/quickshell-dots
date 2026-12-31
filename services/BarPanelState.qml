import Quickshell

Singleton {
    required property string panelId
    readonly property bool open: UIState.barPanel === panelId

    property var icons: []

    function registerIcon(icon) {
        icons = icons.concat(icon)
    }

    function unregisterIcon(icon) {
        icons = icons.filter(item => item !== icon)
    }

    function iconCenter(screen) {
        const icon = icons.find(item => item && item.screen === screen)
        return icon ? icon.bounds.x + icon.bounds.width / 2 : 0
    }

    function show() {
        UIState.barPanel = panelId
    }

    function hide() {
        if (open) UIState.barPanel = ""
    }

    function toggle() {
        if (open) hide()
        else show()
    }
}
