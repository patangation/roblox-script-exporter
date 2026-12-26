"""Small Google Drive desktop OAuth and upload client using only stdlib."""

import base64
import hashlib
import json
import secrets
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

SCOPES = "https://www.googleapis.com/auth/drive.file https://www.googleapis.com/auth/drive.metadata.readonly https://www.googleapis.com/auth/userinfo.email"
TOKEN_URL = "https://oauth2.googleapis.com/token"
API_ROOT = "https://www.googleapis.com/drive/v3"
UPLOAD_ROOT = "https://www.googleapis.com/upload/drive/v3"


def _request(url, data=None, headers=None, method=None):
    request = urllib.request.Request(url, data=data, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            body = response.read()
            return response.status, response.headers, body
    except urllib.error.HTTPError as exc:
        body = exc.read()
        if exc.code == 308:
            return exc.code, exc.headers, body
        detail = body.decode("utf-8", "replace")
        raise RuntimeError(f"Google request failed ({exc.code}): {detail[:500]}") from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"Could not reach Google: {exc.reason}") from exc


def _token_request(fields):
    data = urllib.parse.urlencode(fields).encode("ascii")
    _, _, body = _request(TOKEN_URL, data=data, headers={"Content-Type": "application/x-www-form-urlencoded"})
    return json.loads(body.decode("utf-8"))


def refresh_access_token(client_id, client_secret, refresh_token):
    token = _token_request({"client_id": client_id, "client_secret": client_secret,
                            "refresh_token": refresh_token, "grant_type": "refresh_token"})
    return token["access_token"], token.get("refresh_token", refresh_token)


def authorize(client_id, client_secret, email_hint="", refresh_token=""):
    if refresh_token:
        try:
            token = _token_request({"client_id": client_id, "client_secret": client_secret,
                                    "refresh_token": refresh_token, "grant_type": "refresh_token"})
            access = token["access_token"]
            return access, token.get("refresh_token", refresh_token), _account_email(access, email_hint)
        except Exception:
            pass

    state = secrets.token_urlsafe(24)
    verifier = secrets.token_urlsafe(64)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode("ascii")).digest()).decode("ascii").rstrip("=")
    result = {}

    class CallbackHandler(BaseHTTPRequestHandler):
        def do_GET(self):
            values = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            if not any(key in values for key in ("code", "error", "state")):
                self.send_response(204)
                self.end_headers()
                return
            result["state"] = values.get("state", [""])[0]
            result["code"] = values.get("code", [""])[0]
            result["error"] = values.get("error", [""])[0]
            result["callback_seen"] = True
            # The authorization code is exchanged for tokens only after this
            # callback returns. Avoid implying that Drive is connected here:
            # Google can redirect successfully even when the later token
            # exchange fails (for example, for a mismatched client secret).
            page = ("<html><body><h2>Google sign-in returned to the app</h2>"
                    "<p>The app is now finishing the connection. Check Roblox Script Exporter "
                    "for the result before closing this tab.</p></body></html>")
            payload = page.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, *_args):
            pass

    server = HTTPServer(("127.0.0.1", 0), CallbackHandler)
    server.timeout = 600
    redirect_uri = f"http://127.0.0.1:{server.server_port}/"
    query = {
        "client_id": client_id,
        "redirect_uri": redirect_uri,
        "response_type": "code",
        "scope": SCOPES,
        "access_type": "offline",
        "include_granted_scopes": "true",
        "prompt": "consent",
        "state": state,
        "code_challenge": challenge,
        "code_challenge_method": "S256",
    }
    if email_hint.strip():
        query["login_hint"] = email_hint.strip()
    auth_url = "https://accounts.google.com/o/oauth2/v2/auth?" + urllib.parse.urlencode(query)
    if not webbrowser.open(auth_url):
        server.server_close()
        raise RuntimeError("Could not open the system browser for Google sign-in.")
    deadline = time.monotonic() + 600
    try:
        while not result.get("callback_seen"):
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            server.timeout = min(remaining, 30)
            server.handle_request()
    finally:
        server.server_close()
    if not result.get("callback_seen"):
        raise RuntimeError("Timed out waiting for the Google browser sign-in to finish. Click Connect and complete the browser steps.")
    if result.get("state") != state:
        raise RuntimeError("Google returned an invalid sign-in state. Click Connect and try again.")
    if result.get("error"):
        raise RuntimeError("Google sign-in was not completed: " + result["error"])
    if not result.get("code"):
        raise RuntimeError("Google sign-in timed out. Try Connect again.")
    token = _token_request({
        "client_id": client_id,
        "client_secret": client_secret,
        "code": result["code"],
        "code_verifier": verifier,
        "grant_type": "authorization_code",
        "redirect_uri": redirect_uri,
    })
    access = token["access_token"]
    return access, token.get("refresh_token", refresh_token), _account_email(access, email_hint)


def _account_email(access_token, fallback=""):
    _, _, body = _request("https://www.googleapis.com/oauth2/v2/userinfo", headers={"Authorization": "Bearer " + access_token})
    return json.loads(body.decode("utf-8")).get("email", fallback)


def list_folders(access_token):
    folders = []
    page_token = ""
    while True:
        query = {
            "q": "mimeType = 'application/vnd.google-apps.folder' and trashed = false",
            "pageSize": "1000",
            "orderBy": "name",
            "fields": "nextPageToken,files(id,name,parents)",
        }
        if page_token:
            query["pageToken"] = page_token
        _, _, body = _request(API_ROOT + "/files?" + urllib.parse.urlencode(query),
                              headers={"Authorization": "Bearer " + access_token})
        response = json.loads(body.decode("utf-8"))
        folders.extend(response.get("files", []))
        page_token = response.get("nextPageToken", "")
        if not page_token:
            return folders


def _create_drive_folder(access_token, name, parent_id):
    metadata = {"name": name, "mimeType": "application/vnd.google-apps.folder"}
    if parent_id:
        metadata["parents"] = [parent_id]
    _, _, body = _request(API_ROOT + "/files?fields=id,name", data=json.dumps(metadata).encode("utf-8"),
                          headers={"Authorization": "Bearer " + access_token, "Content-Type": "application/json"}, method="POST")
    return json.loads(body.decode("utf-8"))["id"]


def upload_folder(access_token, local_path, parent_id, drive_name, progress):
    """Upload a local folder tree into a newly created Drive folder."""
    local_path = Path(local_path)
    files = [path for path in local_path.rglob("*") if path.is_file()]
    total = sum(path.stat().st_size for path in files) or 1
    completed = 0
    root_id = _create_drive_folder(access_token, drive_name, parent_id)
    directory_ids = {local_path: root_id}
    directories = sorted((path for path in local_path.rglob("*") if path.is_dir()),
                         key=lambda path: len(path.parts))
    for directory in directories:
        parent = directory_ids[directory.parent]
        directory_ids[directory] = _create_drive_folder(access_token, directory.name, parent)
    for path in files:
        size = path.stat().st_size
        def report(current):
            progress(max(1, min(100, int((completed + current) * 100 / total))))
        upload_file(access_token, path, directory_ids[path.parent], path.name, report)
        completed += size
    progress(100)
    return root_id


def upload_file(access_token, path, parent_id, display_name, progress):
    path = Path(path)
    size = path.stat().st_size
    metadata = {"name": display_name, "parents": [parent_id] if parent_id else []}
    headers = {
        "Authorization": "Bearer " + access_token,
        "Content-Type": "application/json; charset=UTF-8",
        "X-Upload-Content-Type": "application/octet-stream",
        "X-Upload-Content-Length": str(size),
    }
    _, response_headers, _ = _request(UPLOAD_ROOT + "/files?uploadType=resumable&fields=id,name,webViewLink",
                                       data=json.dumps(metadata).encode("utf-8"), headers=headers, method="POST")
    upload_url = response_headers.get("Location")
    if not upload_url:
        raise RuntimeError("Google Drive did not return a resumable upload URL.")
    offset = 0
    # Use larger chunks to limit network round trips while still reporting progress
    # after each acknowledged Drive chunk.
    chunk_size = 8 * 1024 * 1024
    with path.open("rb") as file_obj:
        if size == 0:
            status, _, body = _request(upload_url, data=b"", headers={"Authorization": "Bearer " + access_token,
                                  "Content-Length": "0", "Content-Range": "bytes */0"}, method="PUT")
            if status not in (200, 201):
                raise RuntimeError("Drive did not complete the empty file upload.")
            progress(size)
            return json.loads(body.decode("utf-8"))
        while offset < size:
            chunk = file_obj.read(min(chunk_size, size - offset))
            end = offset + len(chunk) - 1
            status, _, body = _request(upload_url, data=chunk, headers={
                "Authorization": "Bearer " + access_token,
                "Content-Type": "application/octet-stream",
                "Content-Length": str(len(chunk)),
                "Content-Range": f"bytes {offset}-{end}/{size}",
            }, method="PUT")
            offset = end + 1
            progress(offset)
            if status in (200, 201):
                return json.loads(body.decode("utf-8"))
            if status != 308:
                raise RuntimeError(f"Drive upload stopped unexpectedly (HTTP {status}).")
    raise RuntimeError("Drive upload ended before Google confirmed the file.")


def upload_export(access_token, export_root, archive_path, parent_id, compressed, progress):
    root = Path(export_root)
    if compressed:
        archive = Path(archive_path)
        size = archive.stat().st_size

        def report(current):
            progress(100 if not size else max(1, min(100, int(current * 100 / size))))

        upload_file(access_token, archive, parent_id, archive.name, report)
        progress(100)
        return parent_id

    return upload_folder(access_token, root, parent_id, root.name, progress)
