import os
import shutil
import stat
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from pathlib import Path

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gio, GLib, Gtk


def versions(path, roots):
    if ".snapshots" in path.parts or path.is_symlink():
        return

    root = max((r for r in roots if path.is_relative_to(r)),
               key=lambda r: len(r.parts), default=None)
    if root is None or path.stat().st_dev != root.stat().st_dev:
        return

    relative = path.relative_to(root)
    directory = path.is_dir()
    snapshots = root / ".snapshots"
    if not snapshots.is_dir():
        return

    for snap in snapshots.iterdir():
        if not snap.name.isdigit() or snap.is_symlink():
            continue
        try:
            old = snap / "snapshot" / relative
            if old.resolve(strict=True) != old:
                continue
            info = old.stat()
            valid = stat.S_ISDIR if directory else stat.S_ISREG
            if not valid(info.st_mode):
                continue
            stamp = ET.parse(snap / "info.xml").findtext("date")
            utc = datetime.strptime(stamp, "%Y-%m-%d %H:%M:%S").replace(tzinfo=timezone.utc)
            size = "Folder" if directory else GLib.format_size(info.st_size)
            yield int(snap.name), utc.astimezone().strftime("%Y-%m-%d  %H:%M:%S"), size, old
        except (OSError, ValueError, TypeError, ET.ParseError):
            continue


def restore(path, old, number):
    target = path.with_name(f"{path.stem}.snapshot-{number}{path.suffix}")
    with tempfile.NamedTemporaryFile(dir=path.parent) as tmp:
        with old.open("rb") as src:
            shutil.copyfileobj(src, tmp)
        tmp.flush()
        os.fsync(tmp.fileno())
        os.link(tmp.name, target)
    return target


def message(text):
    box = Gtk.MessageDialog(buttons=Gtk.ButtonsType.OK, text="Previous versions")
    box.format_secondary_text(text)
    box.run()
    box.destroy()


def show(path, roots):
    rows = sorted(versions(path, roots), reverse=True)
    if not rows:
        message("No accessible snapshots for this item.")
        return

    dialog = Gtk.Dialog(title="Previous versions")
    dialog.set_default_size(560, 390)
    dialog.set_border_width(12)
    box = dialog.get_content_area()
    box.set_spacing(12)
    box.pack_start(Gtk.Label(label=path.name, xalign=0, wrap=True), False, False, 0)

    model = Gtk.ListStore(int, str, str)
    for number, date, size, _ in rows:
        model.append([number, date, size])

    view = Gtk.TreeView(model=model)
    for index, name in enumerate(("Snapshot", "Date", "Size")):
        cell = Gtk.CellRendererText(xpad=12, ypad=8)
        column = Gtk.TreeViewColumn(name, cell, text=index)
        column.set_expand(index == 1)
        view.append_column(column)

    scroll = Gtk.ScrolledWindow()
    scroll.add(view)
    box.pack_start(scroll, True, True, 0)
    selection = view.get_selection()
    selection.set_mode(Gtk.SelectionMode.BROWSE)
    selection.select_path(Gtk.TreePath.new_first())
    view.connect("row-activated", lambda *_: dialog.response(1))

    dialog.add_button("Close", Gtk.ResponseType.CLOSE)
    dialog.add_button("Open", 1)
    if path.is_file():
        if shutil.which("codium"):
            dialog.add_button("Compare", 2)
        dialog.add_button("Restore copy", 3)
    dialog.show_all()

    while (action := dialog.run()) in (1, 2, 3):
        model, item = selection.get_selected()
        if item is None:
            continue
        number, _, _, old = rows[model.get_path(item).get_indices()[0]]
        try:
            if old.resolve(strict=True) != old:
                raise ValueError("The snapshot path has changed.")
            if action == 1:
                if old.is_dir():
                    subprocess.Popen(["thunar", str(old)])
                else:
                    Gio.AppInfo.launch_default_for_uri(old.as_uri(), None)
            elif action == 2:
                subprocess.Popen(["codium", "--diff", str(old), str(path)])
            else:
                target = restore(path, old, number)
                message(f"Copy saved as {target.name}")
                break
        except (OSError, ValueError, GLib.Error) as error:
            message(str(error))
    dialog.destroy()


if __name__ == "__main__":
    try:
        show(Path(sys.argv[1]).absolute(), [Path(p) for p in sys.argv[2:]])
    except (OSError, ValueError) as error:
        message(str(error))