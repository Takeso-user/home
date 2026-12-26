import Toybox.Lang;

/**
 * Ultra-fast, low-memory ISO/IEC 18004 QR Code Version 3-L (29x29) encoder.
 * Uses a single 841-byte ByteArray and GF(256) log/exp lookup tables with
 * precomputed Reed-Solomon generator logs (~80x fewer VM ops than bit-shift RS)
 * so real Garmin watches (Fenix 7X / 8 / Forerunner / Venu) never trip the Watchdog.
 */
module QrCode {

    public const SIZE = 29;
    const DATA_CODEWORDS = 55;
    const ECC_CODEWORDS = 15;
    // ISO/IEC 18004 Format Info for Error Correction Level L (01) + Mask 0 ((r+c)%2 == 0)
    const FORMAT_L_MASK0 = 0x77C4;

    // Precomputed GF(256) log values of RS generator polynomial terms g[1..15] for ecCount=15
    const RS_GEN_LOG = [8, 183, 61, 91, 202, 37, 51, 58, 58, 237, 140, 124, 5, 99, 105] as Array<Number>;

    var _gfExp as ByteArray?;
    var _gfLog as ByteArray?;

    function ensureGfTables() as Void {
        if (_gfExp != null && _gfLog != null) {
            return;
        }
        var exp = new [512]b;
        var log = new [256]b;
        var x = 1;
        for (var i = 0; i < 255; i++) {
            exp[i] = x;
            exp[i + 255] = x;
            log[x] = i;
            x <<= 1;
            if ((x & 0x100) != 0) {
                x = (x ^ 0x11D) & 0xFF;
            }
        }
        exp[510] = exp[0];
        exp[511] = exp[1];
        _gfExp = exp;
        _gfLog = log;
    }

    /**
     * Encodes an ASCII/UTF-8 string (max 53 bytes) into a compact 841-byte ByteArray
     * where (buf[r * 29 + c] & 1) == 1 indicates a dark module.
     * Returns null if input is empty or exceeds Version 3-L byte capacity (53 bytes).
     */
    public function encodeVersion3LBytes(text as String) as ByteArray? {
        var bytes = text.toUtf8Array();
        var len = bytes.size();
        if (len == 0 || len > 53) {
            return null;
        }

        ensureGfTables();
        var exp = _gfExp as ByteArray;
        var log = _gfLog as ByteArray;

        // 1. Pack 55 data codewords directly in Byte mode (4-bit mode=0100, 8-bit len, data, 4-bit terminator)
        // Byte 0: [0100][len[7..4]]
        // Byte 1: [len[3..0]][b0[7..4]]
        // Byte i+1: [b_{i-1}[3..0]][b_i[7..4]]
        // Byte len+1: [b_{len-1}[3..0]][0000] (4-bit terminator!)
        var allCw = new [DATA_CODEWORDS + ECC_CODEWORDS]b;
        allCw[0] = (0x40 | ((len >> 4) & 0x0F));
        var prevLo = (len & 0x0F) << 4;
        for (var i = 0; i < len; i++) {
            var b = (bytes[i] as Number) & 0xFF;
            allCw[i + 1] = prevLo | ((b >> 4) & 0x0F);
            prevLo = (b & 0x0F) << 4;
        }
        allCw[len + 1] = prevLo; // includes 4-bit 0000 terminator

        // Pad remaining data codewords with alternating 0xEC / 0x11
        var padIdx = 0;
        for (var p = len + 2; p < DATA_CODEWORDS; p++) {
            allCw[p] = ((padIdx & 1) == 0) ? 0xEC : 0x11;
            padIdx += 1;
        }

        // 2. Compute 15 Reed-Solomon ECC codewords using O(1) GF(256) table lookups (825 ops total)
        var rem = new [ECC_CODEWORDS]b;
        for (var i = 0; i < DATA_CODEWORDS; i++) {
            var factor = (allCw[i] ^ rem[0]) & 0xFF;
            if (factor != 0) {
                var fLog = log[factor];
                for (var j = 0; j < ECC_CODEWORDS - 1; j++) {
                    rem[j] = rem[j + 1] ^ exp[fLog + RS_GEN_LOG[j]];
                }
                rem[ECC_CODEWORDS - 1] = exp[fLog + RS_GEN_LOG[ECC_CODEWORDS - 1]];
            } else {
                for (var j = 0; j < ECC_CODEWORDS - 1; j++) {
                    rem[j] = rem[j + 1];
                }
                rem[ECC_CODEWORDS - 1] = 0;
            }
        }
        for (var e = 0; e < ECC_CODEWORDS; e++) {
            allCw[DATA_CODEWORDS + e] = rem[e];
        }

        // 3. Allocate a single 841-byte matrix: bit 0 = dark, bit 1 = reserved function module
        var mat = new [SIZE * SIZE]b;

        // Finder patterns + separators
        placeFinder(mat, 0, 0);
        placeFinder(mat, SIZE - 7, 0);
        placeFinder(mat, 0, SIZE - 7);

        // Alignment pattern at (22, 22) for Version 3
        placeAlignment(mat, 22, 22);

        // Timing patterns
        for (var i = 8; i <= SIZE - 9; i++) {
            var val = ((i & 1) == 0) ? 3 : 2;
            mat[6 * SIZE + i] = val;
            mat[i * SIZE + 6] = val;
        }

        // Dark module at (row=21, col=8)
        mat[21 * SIZE + 8] = 3;

        // Place format info bits (reserves format cells before data placement)
        placeFormatBits(mat, FORMAT_L_MASK0);

        // 4. Zig-zag data + ECC bit placement with Mask 0 ((r + c) % 2 == 0)
        var totalBits = (DATA_CODEWORDS + ECC_CODEWORDS) * 8;
        var bitIdx = 0;
        var upward = true;
        var col = SIZE - 1;
        while (col > 0) {
            if (col == 6) {
                col -= 1; // Skip vertical timing column
            }
            for (var step = 0; step < SIZE; step++) {
                var r = upward ? (SIZE - 1 - step) : step;
                var rowOff = r * SIZE;
                for (var dx = 0; dx < 2; dx++) {
                    var c = col - dx;
                    var idx = rowOff + c;
                    if ((mat[idx] & 2) == 0) {
                        var bit = 0;
                        if (bitIdx < totalBits) {
                            bit = (allCw[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1;
                            bitIdx += 1;
                        }
                        if (((r + c) & 1) == 0) {
                            bit ^= 1;
                        }
                        mat[idx] = bit;
                    }
                }
            }
            upward = !upward;
            col -= 2;
        }

        return mat;
    }

    /**
     * Compatibility wrapper returning Array<Boolean>? for unit tests.
     */
    public function encodeVersion3L(text as String) as Array<Boolean>? {
        var bytes = encodeVersion3LBytes(text);
        if (bytes == null) {
            return null;
        }
        var b = bytes as ByteArray;
        var n = SIZE * SIZE;
        var result = new Array<Boolean>[n];
        for (var i = 0; i < n; i++) {
            result[i] = ((b[i] & 1) == 1);
        }
        return result;
    }

    function placeFinder(mat as ByteArray, top as Number, left as Number) as Void {
        for (var dy = -1; dy <= 7; dy++) {
            var r = top + dy;
            if (r < 0 || r >= SIZE) {
                continue;
            }
            var rowOff = r * SIZE;
            for (var dx = -1; dx <= 7; dx++) {
                var c = left + dx;
                if (c < 0 || c >= SIZE) {
                    continue;
                }
                var dark = (dx >= 0 && dx <= 6 && dy >= 0 && dy <= 6)
                    && (dx == 0 || dx == 6 || dy == 0 || dy == 6 || (dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4));
                mat[rowOff + c] = dark ? 3 : 2;
            }
        }
    }

    function placeAlignment(mat as ByteArray, centerR as Number, centerC as Number) as Void {
        for (var dy = -2; dy <= 2; dy++) {
            var rowOff = (centerR + dy) * SIZE;
            var ady = (dy < 0) ? -dy : dy;
            for (var dx = -2; dx <= 2; dx++) {
                var adx = (dx < 0) ? -dx : dx;
                var dist = (ady > adx) ? ady : adx;
                mat[rowOff + centerC + dx] = (dist == 0 || dist == 2) ? 3 : 2;
            }
        }
    }

    function placeFormatBits(mat as ByteArray, fmt as Number) as Void {
        var tlRows = [8, 8, 8, 8, 8, 8, 8, 8, 7, 5, 4, 3, 2, 1, 0] as Array<Number>;
        var tlCols = [0, 1, 2, 3, 4, 5, 7, 8, 8, 8, 8, 8, 8, 8, 8] as Array<Number>;
        for (var i = 0; i < 15; i++) {
            var val = (((fmt >> (14 - i)) & 1) == 1) ? 3 : 2;
            mat[tlRows[i] * SIZE + tlCols[i]] = val;
            if (i < 7) {
                mat[(SIZE - 1 - i) * SIZE + 8] = val;
            } else {
                mat[8 * SIZE + (SIZE - 15 + i)] = val;
            }
        }
    }
}
