# Firefox download progress

Firefox requires a WebExtension and a native messaging host to report download
progress. The extension reads active downloads and sends only their combined
progress to the local host; it does not send filenames or URLs. Multiple
known-size downloads are combined by bytes; an unknown size is indeterminate.
Python 3 with PyGObject (`gi`) and a session D-Bus are required.

1. Run `python3 integrations/firefox-progress/install-host.py` from this
   checkout. If using a copied Quickshell installation, run it from that copy.
2. In Firefox open `about:debugging#/runtime/this-firefox`, choose **Load
   Temporary Add-on**, and select `integrations/firefox-progress/manifest.json`.
3. Download a file and look below the Firefox icon in the taskbar.

Firefox removes temporary extensions on restart. Permanent installation requires
an add-on signed by Mozilla; see Firefox's extension signing documentation.
To remove the native host, delete
`~/.mozilla/native-messaging-hosts/org.quickshell.firefox_progress.json`.
