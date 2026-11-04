"""Safe local educational check; creates only its own temporary directory."""
from pathlib import Path
import json
import os
import platform
import shutil
import tempfile


def identity(path, follow=True):
    info = path.stat() if follow else path.lstat()
    return info.st_dev, info.st_ino


def main():
    with tempfile.TemporaryDirectory(prefix="netology-links-") as scratch:
        root = Path(scratch)
        home = root / "home"
        tmp = root / "tmp"
        home.mkdir()
        tmp.mkdir()
        source_dir = home / "test"
        source_dir.mkdir()
        original = source_dir / "test_123"
        original.write_text("hello\n")
        soft = tmp / "soft_link"
        soft.symlink_to(source_dir, target_is_directory=True)
        copied = tmp / "test_123"
        shutil.copyfile(soft / "test_123", copied)
        hard = tmp / "hard_link"
        os.link(copied, hard)
        results = {
            "copy_is_separate_inode": identity(original) != identity(copied),
            "hard_link_is_same_inode": identity(hard) == identity(copied),
            "hard_link_count_is_two": copied.stat().st_nlink == 2,
            "symbolic_link_has_own_inode": identity(soft, False) != identity(source_dir),
            "symbolic_link_resolves_to_directory": identity(soft) == identity(source_dir),
        }
        original.write_text("changed\n")
        results["copy_unchanged_after_original_edit"] = copied.read_text() == "hello\n"
        conflict = home / "netology"
        conflict.write_text("keep\n")
        try:
            conflict.mkdir()
        except FileExistsError:
            results["file_blocks_directory_same_name"] = True
        else:
            results["file_blocks_directory_same_name"] = False
        assert all(results.values()), results
        print(json.dumps({"checked_on": "2026-10-27", "platform": platform.system(),
                          "scope": "local temporary files only; no Linux VM, XFS or Btrfs run",
                          "results": results}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
