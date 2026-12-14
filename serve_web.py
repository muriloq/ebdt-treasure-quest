#!/usr/bin/env python3
"""Serve o site, a documentação e os emuladores de Em Busca dos Tesouros."""
from argparse import ArgumentParser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import mimetypes
import os
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE if (HERE / "emuladores/index.html").is_file() else HERE / "dist"
mimetypes.add_type("application/wasm", ".wasm")


class SiteHandler(SimpleHTTPRequestHandler):
    """Serve intervalos de bytes pedidos pelo player de vídeo HTML."""

    def send_head(self):
        self.remaining = None
        request_range = re.fullmatch(r"bytes=(\d*)-(\d*)", self.headers.get("Range", ""))
        path = Path(self.translate_path(self.path))
        if not request_range or not any(request_range.groups()) or path.suffix.lower() not in {".mp4", ".webm"}:
            return super().send_head()

        try:
            video = path.open("rb")
        except OSError:
            return super().send_head()

        stat = os.fstat(video.fileno())
        size = stat.st_size
        modified = self.date_time_string(stat.st_mtime)
        if self.headers.get("If-Range", modified) != modified:
            video.close()
            return super().send_head()

        first, last = request_range.groups()
        if first:
            start, end = int(first), min(int(last) if last else size - 1, size - 1)
        else:
            start, end = max(0, size - int(last)), size - 1
        if start > end:
            video.close()
            self.send_response(416)
            self.send_header("Content-Range", f"bytes */{size}")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return None

        video.seek(start)
        self.remaining = end - start + 1
        self.send_response(206)
        self.send_header("Content-Type", self.guess_type(str(path)))
        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.send_header("Content-Length", str(self.remaining))
        self.send_header("Last-Modified", modified)
        self.end_headers()
        return video

    def end_headers(self):
        if Path(self.translate_path(self.path)).suffix.lower() in {".mp4", ".webm"}:
            self.send_header("Accept-Ranges", "bytes")
        super().end_headers()

    def copyfile(self, source, outputfile):
        if self.remaining is None:
            return super().copyfile(source, outputfile)
        remaining = self.remaining
        while remaining:
            data = source.read(min(remaining, 64 * 1024))
            if not data:
                break
            outputfile.write(data)
            remaining -= len(data)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="127.0.0.1", help="interface de rede (padrão: somente local)")
    parser.add_argument("--port", type=int, default=8000)
    args = parser.parse_args()
    server = ThreadingHTTPServer((args.host, args.port), partial(SiteHandler, directory=str(ROOT)))
    print(f"EBDT: http://localhost:{args.port}/", flush=True)
    print(f"Documentação: http://localhost:{args.port}/documentacao/", flush=True)
    print(f"Emuladores: http://localhost:{args.port}/emuladores/", flush=True)
    print(f"ZX81: http://localhost:{args.port}/zx81/", flush=True)
    print(f"Defenda-se: http://localhost:{args.port}/defenda-se/", flush=True)
    print(f"CoCo:  http://localhost:{args.port}/coco/", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nServidor encerrado.")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
