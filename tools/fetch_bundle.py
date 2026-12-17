import sys, struct, zlib, os, urllib.request

HOST = 'http://level3.blizzard.com'
PATH = 'tpr/wow'

def blte_decode(data):
    assert data[:4] == b'BLTE'
    hs = struct.unpack('>I', data[4:8])[0]
    out = bytearray()
    if hs == 0:
        return _dc(data[8:9], data[9:])
    cc = struct.unpack('>I', b'\x00'+data[9:12])[0]
    pos = 12; sizes = []
    for _ in range(cc):
        cs, us = struct.unpack('>II', data[pos:pos+8]); pos += 8+16; sizes.append(cs)
    dpos = hs
    for cs in sizes:
        blk = data[dpos:dpos+cs]; dpos += cs
        out += _dc(blk[0:1], blk[1:])
    return bytes(out)

def _dc(mode, body):
    if mode == b'N': return body
    if mode == b'Z': return zlib.decompress(body)
    raise ValueError('mode %r' % mode)

def build_index(enc):
    assert enc[:2] == b'EN'
    hs_c = enc[3]; hs_e = enc[4]
    ckey_page_kb = struct.unpack('>H', enc[5:7])[0]
    ckey_page_count = struct.unpack('>I', enc[9:13])[0]
    espec = struct.unpack('>I', enc[18:22])[0]
    pos = 22 + espec
    idx_entry = hs_c + 16
    first = [enc[pos+i*idx_entry:pos+i*idx_entry+hs_c] for i in range(ckey_page_count)]
    pages_start = pos + ckey_page_count*idx_entry
    return (enc, hs_c, hs_e, ckey_page_kb*1024, ckey_page_count, first, pages_start)

def resolve(idx, target_hex):
    enc, hs_c, hs_e, page_bytes, pc, first, pages_start = idx
    target = bytes.fromhex(target_hex)
    lo, hi, cand = 0, pc-1, 0
    while lo <= hi:
        mid = (lo+hi)//2
        if first[mid] <= target: cand = mid; lo = mid+1
        else: hi = mid-1
    for p in (cand, cand+1 if cand+1 < pc else cand):
        q = pages_start + p*page_bytes; end = q + page_bytes
        while q < end:
            kc = enc[q]
            if kc == 0: break
            ck = enc[q+6:q+6+hs_c]
            ekpos = q+6+hs_c
            ek = enc[ekpos:ekpos+hs_e]
            q = ekpos + kc*hs_e
            if ck == target:
                return ek.hex()
    return None

def download(ekey_hex, dest):
    url = '%s/%s/data/%s/%s/%s' % (HOST, PATH, ekey_hex[0:2], ekey_hex[2:4], ekey_hex)
    with urllib.request.urlopen(url, timeout=120) as r:
        blob = r.read()
    data = blte_decode(blob)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with open(dest, 'wb') as f:
        f.write(data)
    return len(data)

if __name__ == '__main__':
    enc_path = sys.argv[1]; list_path = sys.argv[2]; outroot = sys.argv[3]
    enc = blte_decode(open(enc_path, 'rb').read())
    idx = build_index(enc)
    for line in open(list_path):
        line = line.strip()
        if not line or line.startswith('#'): continue
        chash, rel = line.split(None, 1)
        ek = resolve(idx, chash)
        if not ek:
            print('MISS %s %s' % (chash, rel)); continue
        dest = os.path.join(outroot, rel)
        try:
            n = download(ek, dest)
            print('OK   %-10d %s' % (n, rel))
        except Exception as e:
            print('FAIL %s %s (%s)' % (chash, rel, e))
