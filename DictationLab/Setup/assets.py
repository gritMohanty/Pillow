"""Optional provisioning, kept outside the offline app and build."""
from pathlib import Path
from hashlib import sha1, sha256
from tempfile import NamedTemporaryFile
import argparse
import json
import shutil
import subprocess

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent / ".lab" / "models"

def valid(path, item):
    if not path.is_file() or path.stat().st_size != item['size']:
        return False
    digest = item['digest']
    # Non-LFS artifacts use Hugging Face's Git blob ID.
    hasher = sha256() if len(digest) == 64 else sha1(f"blob {item['size']}\0".encode())
    with path.open('rb') as stream:
        while block := stream.read(1024 * 1024):
            hasher.update(block)
    return hasher.hexdigest() == digest

def main():
    data = json.loads((HERE/'assets.json').read_text())
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--fetch', nargs='+', choices=list(data), help='Explicitly download named models.')
    args = cli.parse_args()
    for key in args.fetch or data:
        info = data[key]
        folder = ROOT/key
        pending = []
        for f in info['files']:
            target = (folder/f['name']).resolve()
            if not target.is_relative_to(folder) or not target.is_relative_to(HERE.parent):
                raise SystemExit('Unexpected model path')
            if not valid(target, f):
                pending.append((target, f))
        size = sum(f['size'] for _, f in pending)
        print(f"{key}  {size/1e6:.1f} MB missing  {folder}")
        if not args.fetch:
            continue
        if shutil.disk_usage(HERE).free < size + 2_000_000_000:
            raise SystemExit('Insufficient space for local setup')
        for target, item in pending:
            if target.exists():
                raise SystemExit(f"File does not match the manifest. Left untouched: {target}")
            target.parent.mkdir(parents=True,exist_ok=True)
            url = f"https://huggingface.co/{info['repo']}/resolve/{info['rev']}/{item['name']}"
            print(item['name'],flush=True)
            with NamedTemporaryFile(dir=target.parent,delete=False) as temp:
                path = Path(temp.name)
            try:
                subprocess.run(['/usr/bin/curl','-q','--proto','=https','--proto-redir','=https',
                                '--fail','--location','--retry','2','--output',str(path),url],check=True)
                if not valid(path,item):
                    raise SystemExit('Integrity check failed')
                path.rename(target)
            finally:
                path.unlink(missing_ok=True)

if __name__ == '__main__':
    main()
