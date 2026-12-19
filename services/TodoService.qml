pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var items: []
    readonly property int pendingCount: {
        let count = 0
        for (let i = 0; i < items.length; i++) {
            if (!items[i].done) count++
        }
        return count
    }

    function save() {
        storage.save(root.items)
    }

    function addTask(text) {
        if (!storage.canEdit()) return
        const clean = (text || "").trim()
        if (clean === "") return
        let copy = root.items.slice()
        copy.unshift({ text: clean, done: false })
        root.items = copy
        save()
    }

    function toggleTask(index) {
        if (!storage.canEdit()) return
        if (index < 0 || index >= root.items.length) return
        let copy = root.items.slice()
        copy[index] = { text: copy[index].text, done: !copy[index].done }
        root.items = copy
        save()
    }

    function removeTask(index) {
        if (!storage.canEdit()) return
        if (index < 0 || index >= root.items.length) return
        let copy = root.items.slice()
        copy.splice(index, 1)
        root.items = copy
        save()
    }

    function clearCompleted() {
        if (!storage.canEdit()) return
        root.items = root.items.filter(item => !item.done)
        save()
    }

    PersistentList {
        id: storage
        filename: "todos.json"
        onLoaded: function(items) { root.items = items }
    }
}
