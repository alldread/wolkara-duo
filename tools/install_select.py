import sys, struct, zlib

def blte_decode(data):
    assert data[:4] == b'BLTE', 'not BLTE'
    header_size = struct.unpack('>I', data[4:8])[0]
    out = bytearray()
    if header_size == 0:
        out += _dechunk(data[8:9], data[9:]); return bytes(out)
    chunk_count = struct.unpack('>I', b'\x00' + data[9:12])[0]
    pos = 12; chunks = []
    for _ in range(chunk_count):
        csize, usize = struct.unpack('>II', data[pos:pos+8]); pos += 8 + 16
        chunks.append((csize, usize))
    dpos = header_size
    for csize, usize in chunks:
        block = data[dpos:dpos+csize]; dpos += csize
        out += _dechunk(block[0:1], block[1:])
    return bytes(out)

def _dechunk(mode, body):
    if mode == b'N': return body
    if mode == b'Z': return zlib.decompress(body)
    raise ValueError('mode %r' % mode)

def parse_install(buf):
    assert buf[:2] == b'IN'
    hash_size = buf[3]
    num_tags = struct.unpack('>H', buf[4:6])[0]
    num_entries = struct.unpack('>I', buf[6:10])[0]
    pos = 10
    entry_bytes = (num_entries + 7) // 8
    tags = {}
    for _ in range(num_tags):
        end = buf.index(b'\x00', pos); name = buf[pos:end].decode(); pos = end + 1
        pos += 2  # type
        mask = buf[pos:pos+entry_bytes]; pos += entry_bytes
        tags[name] = mask
    entries = []
    for _ in range(num_entries):
        end = buf.index(b'\x00', pos); name = buf[pos:end].decode(); pos = end + 1
        chash = buf[pos:pos+hash_size]; pos += hash_size
        size = struct.unpack('>I', buf[pos:pos+4])[0]; pos += 4
        entries.append((name, chash.hex(), size))
    return tags, entries, num_entries

def has(mask, idx):
    return bool(mask[idx // 8] & (0x80 >> (idx % 8)))

if __name__ == '__main__':
    data = open(sys.argv[1], 'rb').read()
    dec = blte_decode(data)
    tags, entries, ne = parse_install(dec)
    want = [t for t in sys.argv[2:]] or ['OSX', 'arm64']
    masks = [tags[t] for t in want]
    print('# entries matching ALL of: %s' % ', '.join(want))
    total = 0; n = 0
    for i, (name, chash, size) in enumerate(entries):
        if all(has(m, i) for m in masks):
            n += 1; total += size
            print('%10d  %s  %s' % (size, chash, name))
    print('# %d files, %d bytes (%.1f MB)' % (n, total, total/1e6))
