import QtQuick
import QtQuick.LocalStorage

QtObject {
    property var database: null

    function run(callback) {
        try {
            if (!database) {
                database = LocalStorage.openDatabaseSync("Karaoke", "1.0", "Letras", 16777216)
                database.transaction(tx => tx.executeSql("CREATE TABLE IF NOT EXISTS lyrics (id TEXT PRIMARY KEY, data TEXT, updated INTEGER)"))
            }
            database.transaction(callback)
        } catch (e) {
            console.warn("Karaoke cache", e)
        }
    }

    function read(key) {
        let data = {}
        run(tx => {
            const rows = tx.executeSql("SELECT data FROM lyrics WHERE id=?", [key]).rows
            if (rows.length) data = JSON.parse(rows.item(0).data)
        })
        return data
    }

    function save(key, data) {
        run(tx => {
            tx.executeSql("INSERT OR REPLACE INTO lyrics VALUES (?, ?, ?)", [key, JSON.stringify(data), Date.now()])
            tx.executeSql("DELETE FROM lyrics WHERE id IN (SELECT id FROM lyrics WHERE id != 'mode' ORDER BY updated DESC LIMIT -1 OFFSET 250)")
        })
    }
}
