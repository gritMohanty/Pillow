#!/usr/bin/env python3
"""Verify the packaged app using an Indian English system voice. No microphone."""
import argparse
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parent.parent
app = root / "dist/Pillow Dictation Lab.app/Contents/MacOS/Lab"
cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument('--paced', action='store_true', help='Also require live updates from each engine.')
cli.add_argument('--available', action='store_true', help='Test all ready engines instead of requiring all three and en_IN.')
args = cli.parse_args()
options = ['--check-lab', '--verify-models']
if args.paced:
    options.append('--paced')
if args.available:
    options.append('--available')
for gap in ('', '[[slnc 1400]] '):
    print("Paused fixture" if gap else "Continuous fixture", flush=True)
    with tempfile.TemporaryDirectory(dir=root/'.lab') as temp:
        source = Path(temp) / 'synthetic.aiff'
        subprocess.run(['/usr/bin/say', '-v', 'Aman', '-r', '145', '-o', source,
                        'The river was quiet. ' + gap + 'The blue boat came back after sunset.'], check=True)
        samples = subprocess.check_output(['ffmpeg', '-nostdin', '-v', 'error', '-i', source,
                                           '-ac', '1', '-ar', '16000', '-f', 'f32le', 'pipe:1'])
    result = subprocess.run([app, *options], input=samples, timeout=180)
    if result.returncode:
        raise SystemExit(result.returncode)
