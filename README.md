# Nimble

A minimal Linux notes app. Write Markdown, browse notes by date, search by title or body, and sync across devices when you choose.

## Run

```sh
./bin/build
./bin/run
```

The first launch through `bin/run` uses `data/vault/` in this project. **Folder** in the library can choose an empty folder or an existing Nimble vault; that choice is remembered. Use `NIMBLE_VAULT=/absolute/path ./bin/run` to override it. The installed executable defaults to `Documents/Nimble` on first launch.

Build with a C++17 compiler, qmake6, make, and Qt 6 with Quick Controls, Quick Dialogs, and the SQLite driver with FTS5. Nimble uses the XDG desktop portal for desktop integration and Git for optional sync.

The default fonts are Geist for controls and Geist Mono for writing. Use the font picker to change the writing font.

## Writing and dates

- Press `Ctrl+N` to open the library and focus the new-note title. Press `Ctrl+L` to toggle the library and calendar.
- Choose a date, enter a title, then press **+** or Enter. You can create several notes on the same day, including past dates.
- Click the month/year heading to jump to another month or year. **Today** returns to the current local date. Dots mark dates with notes.
- Press `Ctrl+F` to find text in the open note. Library search checks titles and bodies. Use **All notes** to remove the date filter.
- Press `Ctrl+S` to save or `Ctrl+O` to open a Markdown file. Press `F1` for all editor shortcuts.

Named files autosave after a short pause. Scratch documents need a first save. A note's first line supplies its library title. Its calendar date is independent of when you last edited it.

Open **⋯ → Change date** beside a note in the library, enter the new date as `YYYY-MM-DD`, and save. The note keeps its ID. To remove it from the calendar and regular search, choose **⋯ → Move to trash**. Open **Trash** in the library and click **Restore** beside the note to return it to its last assigned date.

## Sync

Git keeps snapshots, called commits, in your vault. The remote is the shared repository your devices connect to. When you click **Sync**, Nimble records local changes in a commit, fetches the remote's `main` branch, combines changes, and pushes the result. Active and trashed Markdown travel with the vault. Keep unrelated files outside that folder.

1. On your first device, create an empty private repository with a Git host. Set up Git authentication on each device using an SSH key available to your SSH agent or an HTTPS credential helper. Run `git ls-remote REPOSITORY_URL` in a terminal to check access. An empty repository can return no output. Nimble uses those credentials without prompting.
2. In Nimble, open the notes library with `Ctrl+L`. Choose **Sync**, enter the repository's SSH or HTTPS URL, and click **Sync**. That saves the URL and syncs the current vault.
3. After the first sync, clone your notes repository on each other device with `git clone --branch main REPOSITORY_URL DESTINATION_FOLDER`. In Nimble, choose **Folder** and select the clone. Open **Sync**, enter the clone's exact URL, and click **Sync**. To check that URL, run `git -C DESTINATION_FOLDER remote get-url origin`.

Run Git commands in the personal vault folder. The Nimble source checkout has its own Git history. Your Git host can read the Markdown and its history.

### If sync stops

A connection failure leaves the notes and any new commit on the device. Retry once connected. If changes conflict, Nimble aborts the merge and leaves both histories locally. It uses ordinary Git pushes.

To resolve a conflict, close Nimble and open a terminal in the vault. Run `git merge --no-commit --allow-unrelated-histories FETCH_HEAD` to bring back the just-fetched changes, then `git status` to see what needs attention. Edit the Markdown to keep the text you want, and keep one path per note ID. Run `git add -A` to stage your resolution, then `git commit -m "Resolve note conflict"` to record it. Reopen Nimble and sync. While resolving a merge, `git merge --abort` returns you to the local version and keeps the fetched history.

If Git asks for your identity during a manual commit, set `git config user.name "Your Name"` and `git config user.email "you@example.com"` in the vault. This labels the commit.

## Back up and restore

Save any outstanding edits and close Nimble. Copy the whole vault folder to a new backup location. Include hidden files such as `.nimble-vault` and `.git` if present, along with `notes/` and `trash/`. For example, `cp -a -- "$VAULT" "$BACKUP"` copies the folder to a backup path that does not exist yet. The copy includes saved Markdown that you haven't synced.

To restore, copy the backup to a fresh folder, then select it with **Folder** in the notes library. Open a note from that folder and check **Trash**. Nimble rebuilds search from the copied files. If you want to resume syncing, enter the remote URL again for the restored folder.

## Storage

Nimble stores notes as Markdown. SQLite FTS5 keeps a rebuildable search index on each device. The library displays up to 300 results and indexes files up to 2 MiB. External Markdown files opened with `Ctrl+O` stay in their original locations.

## Attribution

[OmaWrite](https://github.com/omacom/omawrite) inspired Nimble's writing experience. Nimble builds on the original editor under the [MIT license](LICENSE).

The bundled fonts come with separate notices. [Geist and Geist Mono](fonts/geist/OFL.txt) · [IBM Plex Mono](fonts/OFL.txt)
