import sys, struct, zlib

def blte_decode(data):
    assert data[:4] == b'BLTE', 'not BLTE'
    header_size = struct.unpack('>I', data[4:8])[0]
    out = bytearray()
    if header_size == 0:
        # single chunk, rest is one block
        mode = data[8:9]
        body = data[9:]
        out += _dechunk(mode, body)
        return bytes(out)
    flags = data[8]
    chunk_count = struct.unpack('>I', b'\x00' + data[9:12])[0]
    pos = 12
    chunks = []
    for _ in range(chunk_count):
        csize, usize = struct.unpack('>II', data[pos:pos+8])
        pos += 8
        pos += 16  # checksum
        chunks.append((csize, usize))
    dpos = header_size
    for csize, usize in chunks:
        block = data[dpos:dpos+csize]
        dpos += csize
        mode = block[0:1]
        out += _dechunk(mode, block[1:])
    return bytes(out)

def _dechunk(mode, body):
    if mode == b'N':
        return body
    if mode == b'Z':
        return zlib.decompress(body)
    raise ValueError('unsupported mode %r' % mode)

def parse_install(buf):
    assert buf[:2] == b'IN', 'not install manifest: %r' % buf[:2]
    version = buf[2]
    hash_size = buf[3]
    num_tags = struct.unpack('>H', buf[4:6])[0]
    num_entries = struct.unpack('>I', buf[6:10])[0]
    pos = 10
    entry_bytes = (num_entries + 7) // 8
    tags = []
    for _ in range(num_tags):
        end = buf.index(b'\x00', pos)
        name = buf[pos:end].decode('utf-8', 'replace')
        pos = end + 1
        ttype = struct.unpack('>H', buf[pos:pos+2])[0]
        pos += 2
        pos += entry_bytes  # bitmask
        tags.append((name, ttype))
    return version, hash_size, num_tags, num_entries, tags

if __name__ == '__main__':
    data = open(sys.argv[1], 'rb').read()
    dec = blte_decode(data)
    v, hs, nt, ne, tags = parse_install(dec)
    print('install manifest version=%d hashSize=%d tags=%d entries=%d' % (v, hs, nt, ne))
    print('--- tags ---')
    for name, ttype in tags:
        print('  type=%d  %s' % (ttype, name))
