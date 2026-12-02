#!/usr/bin/env python3
"""Color-only edit of reference A (~/Downloads/logo.png) into the current lmmlab
hex-sticker palette. qwen-image-3.0-pro, n=2. Self-contained detached driver."""
import json, base64, subprocess, sys, pathlib, time

HOME = pathlib.Path.home()
DD = HOME / 'Develop/R/lmmlab/design/logo_round_2026-12-02'
DD.mkdir(parents=True, exist_ok=True)
SRC = '/Users/meguty/Downloads/logo.png'
DOWNSCALED = '/tmp/refA_1024.png'
EP = 'https://token-plan.ap-southeast-1.maas.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation'

# key from ~/.hermes/.env (never echo)
key = None
for line in (HOME / '.hermes/.env').read_text().splitlines():
    line = line.strip()
    if line.startswith('HERMES_CUSTOM_QWEN_API_KEY=') and not line.startswith('#'):
        key = line.split('=', 1)[1].strip().strip('"').strip("'")
if not key:
    sys.exit('no key')

# downscale source so base64 stays small and edit returns a sane size
subprocess.run(['sips', '-Z', '1024', SRC, '--out', DOWNSCALED], check=True,
               stdout=subprocess.DEVNULL)
b64 = base64.b64encode(open(DOWNSCALED, 'rb').read()).decode()

PROMPT = (
    "This is a COLOR-ONLY edit. Keep the composition 100% identical: the same floating 3D "
    "icon (ascending rounded bars, rising trend line, four node spheres, translucent swept "
    "ribbon), the same positions, camera angle, glossy floor, soft shadows, and the same "
    "all-lowercase extruded wordmark 'lmmlab' with identical letterforms and spelling. "
    "Change ONLY the colors, to this palette: deep amber gold #dba546 with light gold "
    "#f5d381 highlights, sea teal #3abba0 with sage #99c79f highlights, on a dark "
    "charcoal-navy ground #10141f. Specifically: 1) replace the pale periwinkle background "
    "with a dark charcoal-navy gradient studio scene (same lighting falloff); 2) the bars "
    "become graduated sea teal #3abba0 (brightest faces toward the trend line) with sage "
    "#99c79f rim light and dark teal shadow sides; 3) the rising trend line and all four "
    "node spheres become amber gold #dba546 with #f5d381 specular highlights; 4) the "
    "ribbon becomes translucent dark navy with a thin teal edge light; 5) the wordmark "
    "'lmm' becomes sea teal #3abba0 and 'lab' becomes amber gold #dba546, both with warm "
    "light tops like the original 3D extrusion; 6) the floor becomes dark glossy glass "
    "with faint teal-gold reflections. Keep the same saturation and premium 3D gloss as "
    "the source. No text changes, no geometry changes, no new objects."
)

body = {
    "model": "qwen-image-3.0-pro",
    "input": {"messages": [{"role": "user", "content": [
        {"image": "data:image/png;base64," + b64},
        {"text": PROMPT}]}]},
    "parameters": {"n": 2, "watermark": False}
}
(DD / 'refA_sticker_req.json').write_text(json.dumps(
    {k: v for k, v in body.items() if k != 'input'} |
    {"input_note": "source image base64 omitted from saved req", "prompt": PROMPT},
    indent=1, ensure_ascii=False))

t0 = time.time()
REQ_TMP = '/tmp/refA_body.json'
open(REQ_TMP, 'w').write(json.dumps(body))
# key + body via curl config on stdin: argv leaks nothing and survives secret-redaction
cfg = f'silent\nshow-error\nmax-time = 600\nurl = "{EP}"\nheader = "Authorization: Bearer {key}"\nheader = "Content-Type: application/json"\nrequest = POST\ndata-binary = "@{REQ_TMP}"\n'
r = subprocess.run(['curl', '-K', '-'], input=cfg, capture_output=True, text=True)
(DD / 'refA_sticker_resp.json').write_text(r.stdout)
try:
    resp = json.loads(r.stdout)
    urls = [item['image'] for ch in resp['output']['choices']
            for item in ch['message']['content'] if item.get('type') == 'image']
except Exception as e:
    print(f'PARSE FAIL after {time.time()-t0:.0f}s: {e}; head={r.stdout[:400]} stderr={r.stderr[:200]}')
    sys.exit(1)
for i, u in enumerate(urls, 1):
    out = DD / f'refA_sticker_{i}.png'
    subprocess.run(['curl', '-sS', '-m', '120', '-o', str(out), u], check=True)
    subprocess.run(['sips', '-Z', '1024', str(out), '--out', str(out)],
                   check=True, stdout=subprocess.DEVNULL)
    print(f'{out} ok {out.stat().st_size} ({time.time()-t0:.0f}s)')
print('DRIVER DONE')
