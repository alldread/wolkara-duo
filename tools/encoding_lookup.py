import sys, struct, zlib, bisect

def blte_decode(data):
    assert data[:4] == b'BLTE'
    header_size = struct.unpack('>I', data[4:8])[0]
    out = bytearray()
    if header_size == 0:
        out += _dc(data[8:9], data[9:]); return bytes(out)
    cc = struct.unpack('>I', b'\x00'+data[9:12])[0]
    pos=12; chunks=[]
    for _ in range(cc):
        cs,us = struct.unpack('>II', data[pos:pos+8]); pos+=8+16; chunks.append(cs)
    dpos=header_size
    for cs in chunks:
        blk=data[dpos:dpos+cs]; dpos+=cs
        out += _dc(blk[0:1], blk[1:])
    return bytes(out)

def _dc(mode, body):
    if mode==b'N': return body
    if mode==b'Z': return zlib.decompress(body)
    raise ValueError('mode %r'%mode)

def lookup(buf, target_hex):
    target = bytes.fromhex(target_hex)
    assert buf[:2]==b'EN'
    hs_c = buf[3]; hs_e = buf[4]
    ckey_page_kb = struct.unpack('>H', buf[5:7])[0]
    ckey_page_count = struct.unpack('>I', buf[9:13])[0]
    espec_sz = struct.unpack('>I', buf[18:22])[0]
    pos = 22 + espec_sz
    # page index
    idx_entry = hs_c + 16
    first_keys = []
    for i in range(ckey_page_count):
        fk = buf[pos + i*idx_entry : pos + i*idx_entry + hs_c]
        first_keys.append(fk)
    pages_start = pos + ckey_page_count*idx_entry
    page_bytes = ckey_page_kb*1024
    # find candidate page: last page with first_key <= target
    lo,hi=0,ckey_page_count-1; cand=0
    while lo<=hi:
        mid=(lo+hi)//2
        if first_keys[mid] <= target: cand=mid; lo=mid+1
        else: hi=mid-1
    # scan candidate page (and neighbor for safety)
    for p in (cand, cand+1 if cand+1<ckey_page_count else cand):
        off = pages_start + p*page_bytes
        q = off; end = off + page_bytes
        while q < end:
            kc = buf[q]
            if kc==0: break
            size = int.from_bytes(buf[q+1:q+6],'big')
            ck = buf[q+6:q+6+hs_c]
            ekpos = q+6+hs_c
            eks = [buf[ekpos+j*hs_e:ekpos+j*hs_e+hs_e] for j in range(kc)]
            q = ekpos + kc*hs_e
            if ck == target:
                print('ckey %s size=%d ekeys=%s' % (target_hex, size, ' '.join(e.hex() for e in eks)))
                return True
    print('NOT FOUND in candidate page(s) %d' % cand)
    return False

if __name__=='__main__':
    data=open(sys.argv[1],'rb').read()
    dec=blte_decode(data)
    for ck in sys.argv[2:]:
        lookup(dec, ck)
