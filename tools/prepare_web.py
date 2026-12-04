from pathlib import Path
import shutil, json, hashlib, csv
import argparse

parser = argparse.ArgumentParser(description='Prepare a fresh Godot Web export for static hosting.')
parser.add_argument('output_directory', type=Path)
args = parser.parse_args()
dist = args.output_directory.resolve()
project = Path(__file__).resolve().parents[1]
wasm=dist/'index.wasm'
data=wasm.read_bytes()
chunks=[]
for i,start in enumerate(range(0,len(data),20*1024*1024)):
    name=f'index.wasm.part{i}'
    (dist/name).write_bytes(data[start:start+20*1024*1024])
    chunks.append(name)
wasm.unlink()
js=dist/'index.js'
s=js.read_text().replace('fetch(', 'rootAssetFetch(')
loader='''// Static hosting assets have a 25 MiB per-file limit. Reassemble the unmodified Godot binary.\nasync function rootAssetFetch(input, init) {\n const url = new URL(typeof input === 'string' ? input : input.url, location.href);\n if (url.pathname.endsWith('/index.wasm')) {\n  const buffers = await Promise.all(CHUNKS.map(async name => {\n   const response = await fetch(new URL(name, url), init);\n   if (!response.ok) throw new Error('Game download failed: ' + response.status);\n   return response.arrayBuffer();\n  }));\n  return new Response(new Blob(buffers, {type: 'application/wasm'}), {headers: {'Content-Type': 'application/wasm', 'Content-Length': 'TOTAL'}});\n }\n return fetch(input, init);\n}\n'''.replace('CHUNKS',json.dumps(chunks)).replace('TOTAL',str(len(data)))
js.write_text(loader+s)
shutil.copyfile(project/'web/screen_awake.js', dist/'screen_awake.js')
web_source = project/'web'
for name in ['manifest.webmanifest', 'app-icon-180.png', 'app-icon-192.png', 'app-icon-512.png']:
    shutil.copyfile(web_source/name, dist/name)
html=dist/'index.html'
s=html.read_text().replace('<meta name="viewport" content="width=device-width, user-scalable=no, initial-scale=1.0">','')
s=s.replace('background-color: black;', 'background-color: #191c15;')
s=s.replace('body {', 'body {\n padding: env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left);')
s=s.replace('<head>', '<head>\n\t<link rel="manifest" href="manifest.webmanifest">\n\t<link rel="apple-touch-icon" sizes="180x180" href="app-icon-180.png">\n\t<meta name="apple-mobile-web-app-title" content="Under the Roots">\n\t<meta name="mobile-web-app-capable" content="yes">')
with (project/'localization/strings.csv').open(newline='') as file:
    translations = {row['keys']: row['en'] for row in csv.DictReader(file)}
recovery_text = {
    'title': translations['GRAPHICS_LOST_TITLE'],
    'body': translations['GRAPHICS_LOST_BODY'],
    'action': translations['GRAPHICS_LOST_ACTION'],
}
recovery_json = json.dumps(recovery_text, ensure_ascii=False).replace('</', '<\\/')
s=s.replace('<script src="index.js"></script>', '<script>window.utrRecoveryText = '+recovery_json+';</script>\n\t\t<script src="screen_awake.js"></script>\n\t\t<script src="index.js"></script>')
html.write_text(s)
assert len(data)==sum((dist/n).stat().st_size for n in chunks)
assert hashlib.sha256(data).digest()==hashlib.sha256(b''.join((dist/n).read_bytes() for n in chunks)).digest()
assert all(path.stat().st_size < 25*1024*1024 for path in dist.rglob('*') if path.is_file())
print('PASS: split WASM matches official binary; all static assets below 25 MiB; home-screen assets included')
