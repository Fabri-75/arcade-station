import Foundation

/// Legge l'indice (central directory) di un archivio ZIP senza decomprimerlo:
/// nome, dimensione e CRC di ogni file. Veloce anche su migliaia di archivi.
struct ZipDirectory {
    struct Entry: Equatable {
        let name: String
        let crc: UInt32
        let size: UInt64
    }

    enum ZipError: Error { case unreadable, notZip, truncated }

    let entries: [Entry]

    init(url: URL) throws {
        guard let handle = try? FileHandle(forReadingFrom: url) else { throw ZipError.unreadable }
        defer { handle.closeFile() }
        let fileSize = handle.seekToEndOfFile()
        guard fileSize >= 22 else { throw ZipError.notZip }

        // 1. Cerca il record "End Of Central Directory" negli ultimi 64 KB.
        let tailSize = min(fileSize, 65_557)
        handle.seek(toFileOffset: fileSize - tailSize)
        let tail = handle.readData(ofLength: Int(tailSize))
        guard let eocd = ZipDirectory.lastIndex(of: [0x50, 0x4b, 0x05, 0x06], in: tail) else { throw ZipError.notZip }

        var count = UInt64(tail.le16(eocd + 10))
        var cdSize = UInt64(tail.le32(eocd + 12))
        var cdOffset = UInt64(tail.le32(eocd + 16))

        // 2. ZIP64 (archivi molto grandi o con moltissimi file).
        if cdOffset == 0xFFFF_FFFF || count == 0xFFFF, eocd >= 20,
           tail.le32(eocd - 20) == 0x0706_4b50 {
            let z64Offset = tail.le64(eocd - 20 + 8)
            handle.seek(toFileOffset: z64Offset)
            let z64 = handle.readData(ofLength: 56)
            guard z64.count == 56, z64.le32(0) == 0x0606_4b50 else { throw ZipError.truncated }
            count = z64.le64(32); cdSize = z64.le64(40); cdOffset = z64.le64(48)
        }
        guard cdOffset + cdSize <= fileSize, cdSize < 64 * 1024 * 1024 else { throw ZipError.truncated }

        // 3. Legge le voci della central directory.
        handle.seek(toFileOffset: cdOffset)
        let cd = handle.readData(ofLength: Int(cdSize))
        var list: [Entry] = []
        list.reserveCapacity(Int(min(count, 100_000)))
        var p = 0
        while p + 46 <= cd.count, cd.le32(p) == 0x0201_4b50 {
            let crc = cd.le32(p + 16)
            var size = UInt64(cd.le32(p + 24))
            let nameLen = Int(cd.le16(p + 28)), extraLen = Int(cd.le16(p + 30)), commentLen = Int(cd.le16(p + 32))
            guard p + 46 + nameLen + extraLen <= cd.count else { throw ZipError.truncated }
            let nameData = cd.subdata(in: (p + 46)..<(p + 46 + nameLen))
            let name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            if size == 0xFFFF_FFFF {   // dimensione nel campo extra ZIP64
                var e = p + 46 + nameLen
                let end = e + extraLen
                while e + 4 <= end {
                    let id = cd.le16(e), len = Int(cd.le16(e + 2))
                    if id == 0x0001, len >= 8 { size = cd.le64(e + 4); break }
                    e += 4 + len
                }
            }
            if !name.hasSuffix("/") { list.append(Entry(name: name, crc: crc, size: size)) }
            p += 46 + nameLen + extraLen + commentLen
        }
        entries = list
    }

    private static func lastIndex(of sig: [UInt8], in data: Data) -> Int? {
        guard data.count >= sig.count + 18 else { return nil }
        return data.withUnsafeBytes { (buf: UnsafeRawBufferPointer) -> Int? in
            var i = data.count - 22
            while i >= 0 {
                if buf[i] == sig[0] && buf[i + 1] == sig[1] && buf[i + 2] == sig[2] && buf[i + 3] == sig[3] { return i }
                i -= 1
            }
            return nil
        }
    }
}

extension Data {
    /// Letture little-endian a offset relativo all'inizio dei dati (sicure anche su slice).
    func le16(_ o: Int) -> UInt16 {
        let s = startIndex + o
        return UInt16(self[s]) | UInt16(self[s + 1]) << 8
    }
    func le32(_ o: Int) -> UInt32 {
        let s = startIndex + o
        return UInt32(self[s]) | UInt32(self[s + 1]) << 8 | UInt32(self[s + 2]) << 16 | UInt32(self[s + 3]) << 24
    }
    func le64(_ o: Int) -> UInt64 { UInt64(le32(o)) | UInt64(le32(o + 4)) << 32 }
}
