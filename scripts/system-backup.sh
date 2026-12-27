# Sourced by the installer and SDDM sync. The caller supplies run_root.
system_backup() {
    local dest=$1 backup
    if [[ -L $dest ]]; then
        echo "Refusing system symlink: $dest" >&2
        return 1
    fi
    if [[ -e $dest ]]; then
        backup=$(run_root mktemp -d "$dest.backup.XXXXXXXX")
        run_root cp -aT -- "$dest" "$backup/original"
        echo "Backup: $backup/original"
    fi
}
