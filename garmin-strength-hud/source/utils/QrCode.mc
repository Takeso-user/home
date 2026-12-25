import Toybox.Lang;

/**
 * Pure Monkey C ISO/IEC 18004 QR Code Version 3-L (29x29) encoder.
 * Capacity: up to 53 UTF-8 / ASCII bytes (plenty for "https://api.strengthhud.app/p/3Z2MTT").
 * Zero external dependencies; renders cleanly on 240px..454px Garmin MIP & AMOLED screens.
 */
module QrCode {

    public const SIZE = 29;
    const DATA_CODEWORDS = 55;
    const ECC_CODEWORDS = 15;
    // ISO/IEC 18004 Format Info for Error Correction Level L (01) + Mask 0 ((r+c)%2 == 0):
    // Data bits 01000 -> BCH(15,5) = 01000_1101101110 -> XOR 101010000010010 = 111011111000100 (0x77C4)
    const FORMAT_L_MASK0 = 0x77C4;

    /**
     * Encodes an ASCII/UTF-8 string (max 53 bytes) into a flat 29*29 Boolean array (row-major).
     * Returns null if input exceeds Version 3-L byte capacity.
     */
    public function encodeVersion3L(text as String) as Array<Boolean>? {
        var bytes = text.toUtf8Array();
        var len = bytes.size();
        if (len == 0 || len > 53) {
            return null;
        }

        // 1. Build 55 data codewords in Byte mode (mode=0100, 8-bit count)
        var bitBuf = [] as Array<Number>;
        pushBits(bitBuf, 4, 4);      // Byte mode indicator
        pushBits(bitBuf, len, 8);    // Character count
        for (var i = 0; i < len; i++) {
            pushBits(bitBuf, (bytes[i] as Number) & 0xFF, 8);
        }
        // Terminator (up to 4 zero bits)
        var maxBits = DATA_CODEWORDS * 8;
        var term = maxBits - bitBuf.size();
        if (term > 4) {
            term = 4;
        }
        pushBits(bitBuf, 0, term);
        while ((bitBuf.size() % 8) != 0) {
            bitBuf.add(0);
        }

        var dataCw = [] as Array<Number>;
        for (var b = 0; b < bitBuf.size(); b += 8) {
            var val = 0;
            for (var k = 0; k < 8; k++) {
                val = (val << 1) | bitBuf[b + k];
            }
            dataCw.add(val);
        }
        // Pad alternating 0xEC / 0x11
        var padIdx = 0;
        while (dataCw.size() < DATA_CODEWORDS) {
            dataCw.add((padIdx % 2 == 0) ? 0xEC : 0x11);
            padIdx += 1;
        }

        // 2. Compute 15 Reed-Solomon ECC codewords over GF(256) (poly 0x11D)
        var eccCw = computeReedSolomon(dataCw, ECC_CODEWORDS);
        var allCw = [] as Array<Number>;
        for (var i = 0; i < dataCw.size(); i++) {
            allCw.add(dataCw[i]);
        }
        for (var i = 0; i < eccCw.size(); i++) {
            allCw.add(eccCw[i]);
        }

        // 3. Allocate 29x29 matrix (0=unset, 1=light, 2=dark) & function mask
        var n = SIZE * SIZE;
        var modules = new Array<Number>[n];
        var isFunc = new Array<Boolean>[n];
        for (var i = 0; i < n; i++) {
            modules[i] = 0;
            isFunc[i] = false;
        }

        // Finder patterns + separators
        placeFinder(modules, isFunc, 0, 0);
        placeFinder(modules, isFunc, SIZE - 7, 0);
        placeFinder(modules, isFunc, 0, SIZE - 7);

        // Alignment pattern at (22, 22) for Version 3
        placeAlignment(modules, isFunc, 22, 22);

        // Timing patterns
        for (var i = 8; i <= SIZE - 9; i++) {
            var dark = ((i % 2) == 0);
            setFunc(modules, isFunc, 6, i, dark);
            setFunc(modules, isFunc, i, 6, dark);
        }

        // Dark module at (row=21, col=8)
        setFunc(modules, isFunc, 21, 8, true);

        // Place format info bits (reserves format cells before data placement)
        placeFormatBits(modules, isFunc, FORMAT_L_MASK0);

        // 4. Zig-zag data + ECC bit placement with Mask 0 ((r + c) % 2 == 0)
        var totalBits = allCw.size() * 8;
        var bitIdx = 0;
        var upward = true;
        var col = SIZE - 1;
        while (col > 0) {
            if (col == 6) {
                col -= 1; // Skip vertical timing column
            }
            for (var step = 0; step < SIZE; step++) {
                var r = upward ? (SIZE - 1 - step) : step;
                for (var dx = 0; dx < 2; dx++) {
                    var c = col - dx;
                    var idx = r * SIZE + c;
                    if (!isFunc[idx]) {
                        var bit = false;
                        if (bitIdx < totalBits) {
                            var cw = allCw[bitIdx >> 3];
                            bit = (((cw >> (7 - (bitIdx & 7))) & 1) == 1);
                            bitIdx += 1;
                        }
                        if (((r + c) % 2) == 0) {
                            bit = !bit;
                        }
                        modules[idx] = bit ? 2 : 1;
                    }
                }
            }
            upward = !upward;
            col -= 2;
        }

        var result = new Array<Boolean>[n];
        for (var i = 0; i < n; i++) {
            result[i] = (modules[i] == 2);
        }
        return result;
    }

    function pushBits(buf as Array<Number>, value as Number, count as Number) as Void {
        for (var i = count - 1; i >= 0; i--) {
            buf.add((value >> i) & 1);
        }
    }

    function setFunc(modules as Array<Number>, isFunc as Array<Boolean>, r as Number, c as Number, dark as Boolean) as Void {
        if (r < 0 || r >= SIZE || c < 0 || c >= SIZE) {
            return;
        }
        var idx = r * SIZE + c;
        modules[idx] = dark ? 2 : 1;
        isFunc[idx] = true;
    }

    function placeFinder(modules as Array<Number>, isFunc as Array<Boolean>, top as Number, left as Number) as Void {
        for (var dy = -1; dy <= 7; dy++) {
            for (var dx = -1; dx <= 7; dx++) {
                var r = top + dy;
                var c = left + dx;
                if (r < 0 || r >= SIZE || c < 0 || c >= SIZE) {
                    continue;
                }
                var dark = (dx >= 0 && dx <= 6 && dy >= 0 && dy <= 6)
                    && (dx == 0 || dx == 6 || dy == 0 || dy == 6 || (dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4));
                setFunc(modules, isFunc, r, c, dark);
            }
        }
    }

    function placeAlignment(modules as Array<Number>, isFunc as Array<Boolean>, centerR as Number, centerC as Number) as Void {
        for (var dy = -2; dy <= 2; dy++) {
            for (var dx = -2; dx <= 2; dx++) {
                var dist = (dx < 0 ? -dx : dx);
                var ady = (dy < 0 ? -dy : dy);
                if (ady > dist) {
                    dist = ady;
                }
                var dark = (dist == 0 || dist == 2);
                setFunc(modules, isFunc, centerR + dy, centerC + dx, dark);
            }
        }
    }

    function placeFormatBits(modules as Array<Number>, isFunc as Array<Boolean>, fmt as Number) as Void {
        // Copy 1: around top-left finder
        // Bits 14..0 from MSB to LSB
        var tlRows = [8, 8, 8, 8, 8, 8, 8, 8, 7, 5, 4, 3, 2, 1, 0] as Array<Number>;
        var tlCols = [0, 1, 2, 3, 4, 5, 7, 8, 8, 8, 8, 8, 8, 8, 8] as Array<Number>;
        for (var i = 0; i < 15; i++) {
            var bit = (((fmt >> (14 - i)) & 1) == 1);
            setFunc(modules, isFunc, tlRows[i], tlCols[i], bit);
        }
        // Copy 2: bottom-left (bits 14..8) & top-right (bits 7..0)
        for (var i = 0; i < 7; i++) {
            var bit = (((fmt >> (14 - i)) & 1) == 1);
            setFunc(modules, isFunc, SIZE - 1 - i, 8, bit);
        }
        for (var i = 7; i < 15; i++) {
            var bit = (((fmt >> (14 - i)) & 1) == 1);
            setFunc(modules, isFunc, 8, SIZE - 15 + i, bit);
        }
    }

    function gfMul(a as Number, b as Number) as Number {
        var res = 0;
        var aa = a;
        var bb = b;
        for (var i = 0; i < 8; i++) {
            if ((bb & 1) != 0) {
                res ^= aa;
            }
            var hi = (aa & 0x80) != 0;
            aa = (aa << 1) & 0xFF;
            if (hi) {
                aa ^= 0x1D;
            }
            bb >>= 1;
        }
        return res;
    }

    function computeReedSolomon(data as Array<Number>, ecCount as Number) as Array<Number> {
        // Build generator polynomial coefficients (leading 1 implicit)
        var gen = [1] as Array<Number>;
        var root = 1;
        for (var i = 0; i < ecCount; i++) {
            var next = new Array<Number>[gen.size() + 1];
            for (var k = 0; k < next.size(); k++) {
                next[k] = 0;
            }
            for (var j = 0; j < gen.size(); j++) {
                next[j] = next[j] ^ gen[j];
                next[j + 1] = next[j + 1] ^ gfMul(gen[j], root);
            }
            gen = next;
            root = gfMul(root, 2);
        }

        // Polynomial division remainder
        var rem = new Array<Number>[ecCount];
        for (var i = 0; i < ecCount; i++) {
            rem[i] = 0;
        }
        for (var i = 0; i < data.size(); i++) {
            var factor = data[i] ^ rem[0];
            for (var j = 0; j < ecCount - 1; j++) {
                rem[j] = rem[j + 1] ^ gfMul(gen[j + 1], factor);
            }
            rem[ecCount - 1] = gfMul(gen[ecCount], factor);
        }
        return rem;
    }
}
