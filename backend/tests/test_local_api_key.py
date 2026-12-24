import concurrent.futures
import os
import stat
import tempfile
import unittest
from pathlib import Path

from local_api_key import key_matches, read_or_create_api_key


class LocalAPIKeyTests(unittest.TestCase):
    def test_concurrent_creation_publishes_one_private_key(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "api.key"
            with concurrent.futures.ThreadPoolExecutor(max_workers=8) as workers:
                keys = list(workers.map(lambda _: read_or_create_api_key(path), range(16)))
            self.assertEqual(len(set(keys)), 1)
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)
            self.assertEqual(list(Path(root).iterdir()), [path])
            self.assertTrue(key_matches(keys[0], keys[0]))
            for invalid in (None, "", "wrong", "í", "x" * 1025):
                self.assertFalse(key_matches(invalid, keys[0]))

    def test_existing_key_preserved_and_permission_repaired(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "api.key"
            path.write_text("existing-key\n")
            path.chmod(0o644)
            self.assertEqual(read_or_create_api_key(path), "existing-key")
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)

    def test_refuses_symlinks_and_fifos(self):
        with tempfile.TemporaryDirectory() as root:
            target = Path(root) / "other"
            target.write_text("not-an-api-key")
            target.chmod(0o644)
            path = Path(root) / "api.key"
            path.symlink_to(target)
            with self.assertRaises(OSError):
                read_or_create_api_key(path)
            self.assertEqual(stat.S_IMODE(target.stat().st_mode), 0o644)
            path.unlink()
            os.mkfifo(path)
            with self.assertRaises(OSError):
                read_or_create_api_key(path)


if __name__ == "__main__":
    unittest.main()
