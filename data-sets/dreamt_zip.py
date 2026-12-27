"""DREAMT's 64 Hz nights out of PhysioNet's own ZIP of the set, without the rest of it: 1.4 GB in place of the 14 GB
of the single files, which PhysioNet sends uncompressed and slowly.

  dreamt_zip.py index ZIP_URL INDEX        the nights' places in the ZIP, from its last bytes
  dreamt_zip.py night ZIP_URL INDEX S002 OUT.csv

Under your own login in ~/.netrc, by wget (fetch_dreamt.sh says why). A night is kept only when its checksum is right.
"""
import io, os, re, struct, subprocess, sys, time, zipfile, zlib


def part(url, start, n):
    """n bytes of the ZIP from start on. wget has no option for the end, so it is stopped there."""
    w = subprocess.Popen(["wget", "-q", "--tries=3", "--read-timeout=60", f"--start-pos={start}", "-O", "-", url],
                         stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    try:
        while n > 0 and (d := w.stdout.read(min(n, 1 << 16))):
            n -= len(d)
            yield d
    finally:
        w.stdout.close(); w.kill(); w.wait()


class Remote(io.RawIOBase):
    def __init__(self, url):
        said = subprocess.run(["wget", "-q", "-S", "--spider", "--tries=3", url], capture_output=True, text=True).stderr
        self.url, self.at, self.size = url, 0, int(re.findall(r"Content-Length: (\d+)", said)[-1])

    def seekable(self): return True
    def readable(self): return True
    def tell(self): return self.at

    def seek(self, to, whence=0):
        self.at = {0: 0, 1: self.at, 2: self.size}[whence] + to
        return self.at

    def read(self, n=-1):
        d = b"".join(part(self.url, self.at, self.size - self.at if n is None or n < 0 else n))
        self.at += len(d)
        return d


def index(url, out):
    rows = [(m[1], x.header_offset, x.compress_size, x.file_size, x.CRC) for x in zipfile.ZipFile(Remote(url)).infolist()
            if (m := re.search(r"/data_64Hz/(S\d+)_whole_df\.csv$", x.filename)) and x.compress_type == zipfile.ZIP_DEFLATED]
    if len(rows) != 100:
        sys.exit(f"the ZIP lists {len(rows)} nights at 64 Hz, not 100")
    with open(out + ".part", "w") as f:
        f.writelines(" ".join(map(str, r)) + "\n" for r in rows)
    os.replace(out + ".part", out)


def night(url, listed, name, out):
    offset, packed, size, crc = next(map(int, r[1:]) for r in map(str.split, open(listed)) if r[0] == name)
    for wait in (5, 20, 60, 0):
        head, left, seen, total, inflate = b"", packed, 0, 0, zlib.decompressobj(-15)
        with open(out + ".part", "wb") as f:
            # The header before the data: 30 bytes, then a name and extras whose lengths are its last two numbers.
            for d in part(url, offset, 30 + 2 * 65535 + packed):
                if left == packed and head is not None:
                    head += d
                    if len(head) < 30 or len(head) < (start := 30 + sum(struct.unpack("<HH", head[26:30]))):
                        continue
                    assert head[:4] == b"PK\3\4", "not where the index says"
                    d, head = head[start:], None
                d = d[:left]; left -= len(d)
                raw = inflate.decompress(d)
                f.write(raw); seen = zlib.crc32(raw, seen); total += len(raw)
                if not left:
                    break
            raw = inflate.flush(); f.write(raw); seen = zlib.crc32(raw, seen); total += len(raw)
        if (seen, total) == (crc, size):
            return os.replace(out + ".part", out)
        time.sleep(wait)
    sys.exit(f"{name} did not arrive whole")


if __name__ == "__main__":
    {"index": index, "night": night}[sys.argv[1]](*sys.argv[2:])
