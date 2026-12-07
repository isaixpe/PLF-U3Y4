#!/usr/bin/env python3
"""Servidor local de Alerta Fresca, sin dependencias de Python externas."""
from datetime import date
from http.server import HTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import argparse
import errno
import json
import shutil
import subprocess
import sys
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parent
MAX_BODY = 16_384


class Handler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map,
                      '.glb': 'model/gltf-binary', '.js': 'text/javascript',
                      '.mjs': 'text/javascript', '.jpg': 'image/jpeg',
                      '.jpeg': 'image/jpeg', '.png': 'image/png',
                      '.webp': 'image/webp'}

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def respond(self, status, data):
        payload = json.dumps(data, ensure_ascii=False).encode('utf-8')
        self.send_response(status)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(payload)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        self.wfile.write(payload)

    def call_prolog(self, data):
        try:
            result = subprocess.run(
                ['swipl', '-q', '-s', str(ROOT / 'api.pl')],
                input=json.dumps(data, ensure_ascii=False), text=True, encoding='utf-8',
                capture_output=True, timeout=15, cwd=ROOT, check=True,
            )
            response = json.loads(result.stdout)
            self.respond(response.pop('code', 200), response)
        except (subprocess.SubprocessError, OSError, ValueError) as exc:
            print(f'Error al consultar Prolog: {exc}', file=sys.stderr)
            self.respond(500, {'error': 'No se pudo consultar el inventario. Revisa que SWI-Prolog esté instalado y el archivo de datos sea válido.'})

    def read_json(self):
        try:
            length = int(self.headers.get('Content-Length', '0'))
            if not 0 < length <= MAX_BODY:
                raise ValueError()
            value = json.loads(self.rfile.read(length).decode('utf-8'))
            if not isinstance(value, dict):
                raise ValueError()
            return value
        except (ValueError, UnicodeDecodeError):
            self.respond(400, {'error': 'Los datos enviados no son válidos.'})
            return None

    def allowed_static(self, path):
        """Permite solo los archivos de interfaz y recursos previstos."""
        try:
            decoded = unquote(path, errors='strict')
        except UnicodeError:
            return False
        if '\\' in decoded or '\x00' in decoded:
            return False
        parts = decoded.split('/')
        if any(part in ('.', '..') for part in parts):
            return False
        if decoded in ('/', '/index.html', '/styles.css', '/app.js', '/viewer3d.js'):
            candidate = ROOT / ('index.html' if decoded == '/' else decoded.lstrip('/'))
            return candidate.resolve().is_relative_to(ROOT)
        if len(parts) < 3 or parts[0] != '':
            return False
        folder, suffixes = parts[1], {
            'images': {'.jpg', '.jpeg', '.png', '.webp'},
            'models': {'.glb'}, 'vendor': {'.js', '.mjs'},
        }
        if folder not in suffixes or not all(parts[2:]):
            return False
        base = ROOT / folder
        candidate = base.joinpath(*parts[2:])
        # No seguir enlaces simbólicos en la carpeta de imágenes, aunque su
        # destino también esté dentro del proyecto.
        if folder == 'images':
            current = ROOT
            for part in parts[1:]:
                current = current / part
                if current.is_symlink():
                    return False
        return (candidate.suffix.lower() in suffixes[folder]
                and candidate.resolve().is_relative_to(base.resolve())
                and base.resolve().is_relative_to(ROOT))

    def do_GET(self):
        path = urlsplit(self.path).path
        if path == '/api/inventory':
            return self.call_prolog({'action': 'inventory'})
        if path.startswith('/api/'):
            return self.respond(404, {'error': 'Ruta no encontrada.'})
        # No se entregan el inventario ni los archivos fuente del servidor.
        if self.allowed_static(path):
            return super().do_GET()
        self.send_error(404)

    def do_HEAD(self):
        # SimpleHTTPRequestHandler también admite HEAD: aplicar la misma lista.
        if self.allowed_static(urlsplit(self.path).path):
            return super().do_HEAD()
        self.send_error(404)

    def allow_mutation(self):
        origin = self.headers.get('Origin')
        if origin and origin != 'http://' + self.headers.get('Host', ''):
            self.respond(403, {'error': 'Origen no autorizado.'})
            return False
        return True

    def do_POST(self):
        if not self.allow_mutation():
            return
        if self.headers.get_content_type() != 'application/json':
            return self.respond(415, {'error': 'Envía los datos en formato JSON.'})
        path = urlsplit(self.path).path
        if path == '/api/demo':
            if self.read_json() is None:
                return
            return self.call_prolog({'action': 'demo'})
        if path not in ('/api/products', '/api/exit'):
            return self.respond(404, {'error': 'Ruta no encontrada.'})
        data = self.read_json()
        if data is None:
            return
        if path == '/api/products':
            name, category, quantity, expiry = (data.get(k) for k in ('name', 'category', 'quantity', 'expiry'))
            if not isinstance(name, str) or not name.strip() or len(name.strip()) > 100:
                return self.respond(400, {'error': 'Escribe un nombre de hasta 100 caracteres.'})
            if not isinstance(category, str) or not category.strip() or len(category.strip()) > 60:
                return self.respond(400, {'error': 'Escribe una categoría de hasta 60 caracteres.'})
            if type(quantity) is not int or not 1 <= quantity <= 1_000_000:
                return self.respond(400, {'error': 'La cantidad debe ser un entero entre 1 y 1,000,000.'})
            try:
                if not isinstance(expiry, str) or date.fromisoformat(expiry).isoformat() != expiry or int(expiry[:4]) < 1900:
                    raise ValueError()
            except ValueError:
                return self.respond(400, {'error': 'Introduce una fecha válida en formato AAAA-MM-DD.'})
            return self.call_prolog({'action':'add', 'name':name.strip(), 'category':category.strip(), 'quantity':quantity, 'expiry':expiry})
        item_id, quantity = data.get('id'), data.get('quantity')
        if type(item_id) is not int or item_id < 1 or type(quantity) is not int or quantity < 1:
            return self.respond(400, {'error': 'Indica un lote y una cantidad válida.'})
        return self.call_prolog({'action':'exit', 'id':item_id, 'quantity':quantity})

    def do_DELETE(self):
        if not self.allow_mutation():
            return
        parts = urlsplit(self.path).path.strip('/').split('/')
        if len(parts) != 3 or parts[:2] != ['api', 'products'] or not parts[2].isascii() or not parts[2].isdigit() or int(parts[2]) < 1:
            return self.respond(404, {'error':'Ruta no encontrada.'})
        self.call_prolog({'action':'delete', 'id':int(parts[2])})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Inicia Alerta Fresca en esta computadora.')
    parser.add_argument('puerto', nargs='?', type=int, help='puerto local opcional (1-65535)')
    args = parser.parse_args()
    if args.puerto is not None and not 1 <= args.puerto <= 65535:
        parser.error('el puerto debe ser un número entre 1 y 65535')
    if not shutil.which('swipl'):
        sys.exit('Se necesita SWI-Prolog (comando swipl) para iniciar Alerta Fresca.')
    try:
        port = args.puerto if args.puerto is not None else 8000
        try:
            server = HTTPServer(('127.0.0.1', port), Handler)
        except OSError as exc:
            if exc.errno != errno.EADDRINUSE:
                raise
            if args.puerto is not None:
                sys.exit(f'El puerto {port} ya está en uso. Prueba otro puerto o inicia sin indicar uno.')
            print('El puerto 8000 está ocupado; se elegirá otro puerto disponible.', flush=True)
            server = HTTPServer(('127.0.0.1', 0), Handler)
        with server:
            actual_port = server.server_address[1]
            print(f'Alerta Fresca lista en http://127.0.0.1:{actual_port} — Ctrl+C para salir', flush=True)
            server.serve_forever()
    except KeyboardInterrupt:
        print('\nServidor detenido.')
    except OSError as exc:
        sys.exit(f'No se pudo iniciar el servidor local: {exc}')
