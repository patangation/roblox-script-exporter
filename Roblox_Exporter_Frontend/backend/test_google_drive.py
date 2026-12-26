import tempfile
import unittest
from pathlib import Path
from unittest.mock import call, patch

from backend import google_drive


class UploadExportTests(unittest.TestCase):
    def test_uncompressed_export_recreates_folder_hierarchy(self):
        with tempfile.TemporaryDirectory() as temporary:
            export_root = Path(temporary) / "place-export"
            nested_file = export_root / "scripts" / "ServerScriptService" / "main.lua"
            nested_file.parent.mkdir(parents=True)
            nested_file.write_text("print('hello')", encoding="utf-8")

            def folder_id(_access_token, name, parent_id):
                return f"{parent_id}/{name}"

            progress = []
            with patch.object(google_drive, "_create_drive_folder", side_effect=folder_id) as create_folder, \
                    patch.object(google_drive, "upload_file") as upload_file:
                result = google_drive.upload_export(
                    "token", export_root, "", "destination", False, progress.append)

            self.assertEqual(result, "destination/place-export")
            self.assertEqual(create_folder.call_args_list, [
                call("token", "place-export", "destination"),
                call("token", "scripts", "destination/place-export"),
                call("token", "ServerScriptService", "destination/place-export/scripts"),
            ])
            upload_file.assert_called_once_with(
                "token", nested_file, "destination/place-export/scripts/ServerScriptService",
                "main.lua", unittest.mock.ANY)
            self.assertEqual(progress[-1], 100)

    def test_zip_uploads_directly_to_selected_folder(self):
        with tempfile.TemporaryDirectory() as temporary:
            archive = Path(temporary) / "place-export.zip"
            archive.write_bytes(b"zip data")

            with patch.object(google_drive, "_create_drive_folder") as create_folder, \
                    patch.object(google_drive, "upload_file") as upload_file:
                result = google_drive.upload_export(
                    "token", temporary, archive, "destination", True, lambda _value: None)

            self.assertEqual(result, "destination")
            create_folder.assert_not_called()
            self.assertEqual(upload_file.call_args.args[:4], (
                "token", archive, "destination", "place-export.zip"))


if __name__ == "__main__":
    unittest.main()
