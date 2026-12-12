# Image -> textured 3D mesh with the public TRELLIS Space. Run: python trellis_generate.py <seed> [simplify]
import sys, shutil
from gradio_client import Client, handle_file
seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
c = Client("trellis-community/TRELLIS")
c.predict(api_name="/start_session")
pre = c.predict(handle_file('ziking_new.jpg'), api_name="/preprocess_image")
pre = pre if isinstance(pre, str) else pre['path']
shutil.copy(pre, f'pre_{seed}.png')
r = c.predict(handle_file(f'pre_{seed}.png'), [], seed, 7.5, 12, 3.0, 12, 'stochastic', float(sys.argv[2]) if len(sys.argv) > 2 else 0.9, 2048, api_name="/generate_and_extract_glb")
shutil.copy(r[2] if isinstance(r[2], str) else r[2]['value'], f'trellis_{seed}.glb')
print('OK', r)
