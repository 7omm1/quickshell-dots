"use strict";

let port = null;
let polling = false;

function connect() {
    if (port) return port;
    const connection = browser.runtime.connectNative("org.quickshell.firefox_progress");
    port = connection;
    connection.onDisconnect.addListener(() => {
        if (port === connection) port = null;
    });
    return connection;
}

async function updateProgress() {
    if (polling) return;
    polling = true;
    try {
        const downloads = (await browser.downloads.search({ state: "in_progress" }))
            .filter(download => !download.paused);
        let progress = -1;
        if (downloads.length && downloads.every(download => download.totalBytes > 0)) {
            const total = downloads.reduce((sum, download) => sum + download.totalBytes, 0);
            const received = downloads.reduce((sum, download) => sum + Math.max(0, download.bytesReceived), 0);
            progress = Math.min(1, received / total);
        }
        connect().postMessage({ visible: downloads.length > 0, progress });
    } catch (error) {
        console.error("Quickshell download progress:", error);
        port = null;
    } finally {
        polling = false;
    }
}

browser.downloads.onCreated.addListener(updateProgress);
browser.downloads.onChanged.addListener(updateProgress);
browser.downloads.onErased.addListener(updateProgress);
setInterval(updateProgress, 1000);
updateProgress();
