<#
.SYNOPSIS
    Nilly QuickTools — Tool #2: QR Code & Barcode Pro
    ISO/IEC 18004 QR (V1-V20) + 9 Retail & Packaging Barcodes:
      EAN-13, EAN-8, ITF-14 (Bearer Bar), UPC-A, UPC-E, ISBN-13, ISSN, Code 128 (Auto B/C), Code 39
    100% Offline | Static codes NEVER expire | iPhone & Android Native | Vector SVG & 300-DPI PNG

.DESCRIPTION
    created by Nilly graphics (Sotiris Christos)
    https://nillygraphics.com/
#>

Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

if (-not ([System.Management.Automation.PSTypeName]'NillyQrBarcodeEngineV4').Type) {
    Add-Type -ReferencedAssemblies @('System.Drawing') -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

public static class NillyQrBarcodeEngineV4 {
    // =========================================================================
    // 1. ISO/IEC 18004 QR CODE ENCODER (Versions 1-20, Byte Mode UTF-8, L/M/Q/H)
    // =========================================================================
    private static readonly int[] EccFormatBits = { 1, 0, 3, 2 }; // L=01, M=00, Q=11, H=10

    private static readonly int[,] EcPerBlock = {
        { 0,  7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28 },
        { 0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26 },
        { 0, 13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30 },
        { 0, 17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28 }
    };

    private static readonly int[,] NumBlocks = {
        { 0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 4,  4,  4,  4,  4,  6,  6,  6,  6,  7,  8 },
        { 0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5,  5,  8,  9,  9, 10, 10, 11, 13, 14, 16 },
        { 0, 1, 1, 2, 2, 4, 4, 6, 6, 8, 8,  8, 10, 12, 16, 12, 17, 17, 18, 21, 20 },
        { 0, 1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25 }
    };

    private static readonly int[][] AlignCoords = {
        new int[0], new int[0],
        new[] { 6, 18 }, new[] { 6, 22 }, new[] { 6, 26 }, new[] { 6, 30 }, new[] { 6, 34 },
        new[] { 6, 22, 38 }, new[] { 6, 24, 42 }, new[] { 6, 26, 46 }, new[] { 6, 28, 50 },
        new[] { 6, 30, 54 }, new[] { 6, 32, 58 }, new[] { 6, 34, 62 },
        new[] { 6, 26, 46, 66 }, new[] { 6, 26, 48, 70 }, new[] { 6, 26, 50, 74 },
        new[] { 6, 30, 54, 78 }, new[] { 6, 30, 56, 82 }, new[] { 6, 30, 58, 86 }, new[] { 6, 34, 62, 90 }
    };

    private static readonly int[] RawCodewords = {
        0, 26, 44, 70, 100, 134, 172, 196, 242, 292, 346, 404, 466, 532, 581, 655, 733, 815, 901, 991, 1085
    };

    public class QrResult {
        public bool[,] Modules;
        public int Size;
        public int Version;
        public int Mask;
        public int EccLevel;
        public int ByteCount;
    }

    public static QrResult EncodeQr(string text, int eccLevel) {
        if (text == null) text = "";
        if (eccLevel < 0 || eccLevel > 3) eccLevel = 1;
        byte[] dataBytes = Encoding.UTF8.GetBytes(text);

        int version = -1;
        for (int v = 1; v <= 20; v++) {
            int dataCapBytes = RawCodewords[v] - EcPerBlock[eccLevel, v] * NumBlocks[eccLevel, v];
            int headerBits = 4 + (v >= 10 ? 16 : 8);
            if (headerBits + dataBytes.Length * 8 <= dataCapBytes * 8) { version = v; break; }
        }
        if (version == -1)
            throw new InvalidOperationException("Το κείμενο είναι πολύ μεγάλο για QR (δοκίμασε χαμηλότερο ECC M/L ή πιο σύντομο URL).");

        int totalCw = RawCodewords[version];
        int ecLen   = EcPerBlock[eccLevel, version];
        int blocks  = NumBlocks[eccLevel, version];
        int dataCw  = totalCw - ecLen * blocks;

        List<bool> bits = new List<bool>(dataCw * 8);
        AppendBits(bits, 0x4, 4);
        AppendBits(bits, dataBytes.Length, version >= 10 ? 16 : 8);
        foreach (byte b in dataBytes) AppendBits(bits, b, 8);
        AppendBits(bits, 0, Math.Min(4, dataCw * 8 - bits.Count));
        while (bits.Count % 8 != 0) bits.Add(false);

        byte[] dataCodewords = new byte[dataCw];
        int byteIdx = 0;
        for (int i = 0; i < bits.Count; i += 8) {
            byte val = 0;
            for (int j = 0; j < 8; j++) val = (byte)((val << 1) | (bits[i + j] ? 1 : 0));
            dataCodewords[byteIdx++] = val;
        }
        byte padByte = 0xEC;
        while (byteIdx < dataCw) {
            dataCodewords[byteIdx++] = padByte;
            padByte = (padByte == 0xEC) ? (byte)0x11 : (byte)0xEC;
        }

        byte[] allCodewords = AddEccAndInterleave(dataCodewords, totalCw, ecLen, blocks);

        int size = version * 4 + 17;
        bool[,] isFunc = new bool[size, size];
        bool[,] baseMod = new bool[size, size];
        DrawFunctionPatterns(baseMod, isFunc, version, size);
        DrawCodewords(baseMod, isFunc, allCodewords, size);

        int bestMask = 0;
        int bestPenalty = int.MaxValue;
        bool[,] bestMat = null;
        for (int mask = 0; mask < 8; mask++) {
            bool[,] candidate = (bool[,])baseMod.Clone();
            ApplyMask(candidate, isFunc, mask, size);
            DrawFormatBits(candidate, eccLevel, mask, size);
            int pen = ComputePenalty(candidate, size);
            if (pen < bestPenalty) { bestPenalty = pen; bestMask = mask; bestMat = candidate; }
        }

        return new QrResult { Modules = bestMat, Size = size, Version = version, Mask = bestMask, EccLevel = eccLevel, ByteCount = dataBytes.Length };
    }

    private static void AppendBits(List<bool> bits, int val, int len) {
        for (int i = len - 1; i >= 0; i--) bits.Add(((val >> i) & 1) != 0);
    }

    private static byte GfMul(int x, int y) {
        int z = 0;
        for (int i = 7; i >= 0; i--) { z = (z << 1) ^ ((z >> 7) * 0x11D); z ^= ((y >> i) & 1) * x; }
        return (byte)z;
    }

    private static byte[] ComputeRsDivisor(int degree) {
        byte[] res = new byte[degree];
        res[degree - 1] = 1;
        int root = 1;
        for (int i = 0; i < degree; i++) {
            for (int j = 0; j < degree; j++) {
                res[j] = GfMul(res[j], root);
                if (j + 1 < degree) res[j] ^= res[j + 1];
            }
            root = GfMul(root, 2);
        }
        return res;
    }

    private static byte[] ComputeRsRemainder(byte[] data, byte[] divisor) {
        byte[] rem = new byte[divisor.Length];
        foreach (byte b in data) {
            byte factor = (byte)(b ^ rem[0]);
            Array.Copy(rem, 1, rem, 0, rem.Length - 1);
            rem[rem.Length - 1] = 0;
            for (int i = 0; i < divisor.Length; i++) rem[i] ^= GfMul(divisor[i], factor);
        }
        return rem;
    }

    private static byte[] AddEccAndInterleave(byte[] data, int totalCw, int ecLen, int numBlocks) {
        int numShortBlocks = numBlocks - (totalCw % numBlocks);
        int shortDataLen   = (totalCw / numBlocks) - ecLen;
        byte[] rsDiv       = ComputeRsDivisor(ecLen);

        byte[][] dataBlocks = new byte[numBlocks][];
        byte[][] eccBlocks  = new byte[numBlocks][];
        int pos = 0;
        for (int i = 0; i < numBlocks; i++) {
            int dLen = shortDataLen + (i < numShortBlocks ? 0 : 1);
            byte[] blk = new byte[dLen];
            Array.Copy(data, pos, blk, 0, dLen);
            pos += dLen;
            dataBlocks[i] = blk;
            eccBlocks[i]  = ComputeRsRemainder(blk, rsDiv);
        }

        byte[] result = new byte[totalCw];
        int outIdx = 0;
        int maxDataLen = shortDataLen + (numShortBlocks < numBlocks ? 1 : 0);
        for (int i = 0; i < maxDataLen; i++)
            for (int b = 0; b < numBlocks; b++)
                if (i < dataBlocks[b].Length) result[outIdx++] = dataBlocks[b][i];
        for (int i = 0; i < ecLen; i++)
            for (int b = 0; b < numBlocks; b++)
                result[outIdx++] = eccBlocks[b][i];
        return result;
    }

    private static void SetFunc(bool[,] mod, bool[,] isFunc, int x, int y, bool dark) { mod[y, x] = dark; isFunc[y, x] = true; }

    private static void DrawFinder(bool[,] mod, bool[,] isFunc, int cx, int cy, int size) {
        for (int dy = -4; dy <= 4; dy++)
            for (int dx = -4; dx <= 4; dx++) {
                int xx = cx + dx, yy = cy + dy;
                if (xx >= 0 && xx < size && yy >= 0 && yy < size)
                    SetFunc(mod, isFunc, xx, yy, Math.Max(Math.Abs(dx), Math.Abs(dy)) != 2 && Math.Max(Math.Abs(dx), Math.Abs(dy)) != 4);
            }
    }

    private static void DrawAlignment(bool[,] mod, bool[,] isFunc, int cx, int cy) {
        for (int dy = -2; dy <= 2; dy++)
            for (int dx = -2; dx <= 2; dx++)
                SetFunc(mod, isFunc, cx + dx, cy + dy, Math.Max(Math.Abs(dx), Math.Abs(dy)) != 1);
    }

    private static void DrawFunctionPatterns(bool[,] mod, bool[,] isFunc, int version, int size) {
        for (int i = 0; i < size; i++) { SetFunc(mod, isFunc, 6, i, i % 2 == 0); SetFunc(mod, isFunc, i, 6, i % 2 == 0); }
        DrawFinder(mod, isFunc, 3, 3, size);
        DrawFinder(mod, isFunc, size - 4, 3, size);
        DrawFinder(mod, isFunc, 3, size - 4, size);
        int[] coords = AlignCoords[version];
        for (int i = 0; i < coords.Length; i++)
            for (int j = 0; j < coords.Length; j++)
                if (!((i == 0 && j == 0) || (i == 0 && j == coords.Length - 1) || (i == coords.Length - 1 && j == 0)))
                    DrawAlignment(mod, isFunc, coords[i], coords[j]);

        for (int i = 0; i <= 5; i++) SetFunc(mod, isFunc, 8, i, false);
        SetFunc(mod, isFunc, 8, 7, false); SetFunc(mod, isFunc, 8, 8, false); SetFunc(mod, isFunc, 7, 8, false);
        for (int i = 9; i < 15; i++) SetFunc(mod, isFunc, 14 - i, 8, false);
        for (int i = 0; i < 8; i++) SetFunc(mod, isFunc, size - 1 - i, 8, false);
        for (int i = 8; i < 15; i++) SetFunc(mod, isFunc, 8, size - 15 + i, false);
        SetFunc(mod, isFunc, 8, size - 8, true);

        if (version >= 7) {
            int rem = version;
            for (int i = 0; i < 12; i++) rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
            int vBits = (version << 12) | rem;
            for (int i = 0; i < 18; i++) {
                bool bit = ((vBits >> i) & 1) != 0;
                int a = size - 11 + (i % 3), b = i / 3;
                SetFunc(mod, isFunc, a, b, bit);
                SetFunc(mod, isFunc, b, a, bit);
            }
        }
    }

    private static void DrawFormatBits(bool[,] mod, int eccLevel, int mask, int size) {
        int data = (EccFormatBits[eccLevel] << 3) | mask;
        int rem = data;
        for (int i = 0; i < 10; i++) rem = (rem << 1) ^ ((rem >> 9) * 0x537);
        int bits = ((data << 10) | rem) ^ 0x5412;

        for (int i = 0; i <= 5; i++) mod[i, 8] = ((bits >> i) & 1) != 0;
        mod[7, 8] = ((bits >> 6) & 1) != 0; mod[8, 8] = ((bits >> 7) & 1) != 0; mod[8, 7] = ((bits >> 8) & 1) != 0;
        for (int i = 9; i < 15; i++) mod[8, 14 - i] = ((bits >> i) & 1) != 0;
        for (int i = 0; i < 8; i++) mod[8, size - 1 - i] = ((bits >> i) & 1) != 0;
        for (int i = 8; i < 15; i++) mod[size - 15 + i, 8] = ((bits >> i) & 1) != 0;
        mod[size - 8, 8] = true;
    }

    private static void DrawCodewords(bool[,] mod, bool[,] isFunc, byte[] data, int size) {
        int bitIdx = 0, totalBits = data.Length * 8;
        for (int right = size - 1; right >= 1; right -= 2) {
            if (right == 6) right = 5;
            for (int vert = 0; vert < size; vert++)
                for (int j = 0; j < 2; j++) {
                    int x = right - j;
                    int y = (((right + 1) & 2) == 0) ? (size - 1 - vert) : vert;
                    if (!isFunc[y, x] && bitIdx < totalBits) {
                        mod[y, x] = ((data[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1) != 0;
                        bitIdx++;
                    }
                }
        }
    }

    private static void ApplyMask(bool[,] mod, bool[,] isFunc, int mask, int size) {
        for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++) {
                if (isFunc[y, x]) continue;
                bool inv = false;
                switch (mask) {
                    case 0: inv = (x + y) % 2 == 0; break;
                    case 1: inv = y % 2 == 0; break;
                    case 2: inv = x % 3 == 0; break;
                    case 3: inv = (x + y) % 3 == 0; break;
                    case 4: inv = ((x / 3) + (y / 2)) % 2 == 0; break;
                    case 5: inv = (x * y) % 2 + (x * y) % 3 == 0; break;
                    case 6: inv = ((x * y) % 2 + (x * y) % 3) % 2 == 0; break;
                    case 7: inv = ((x + y) % 2 + (x * y) % 3) % 2 == 0; break;
                }
                if (inv) mod[y, x] = !mod[y, x];
            }
    }

    private static int ComputePenalty(bool[,] mod, int size) {
        int pen = 0;
        for (int y = 0; y < size; y++) {
            int run = 1;
            for (int x = 1; x < size; x++) {
                if (mod[y, x] == mod[y, x - 1]) { run++; if (run == 5) pen += 3; else if (run > 5) pen += 1; } else run = 1;
            }
        }
        for (int x = 0; x < size; x++) {
            int run = 1;
            for (int y = 1; y < size; y++) {
                if (mod[y, x] == mod[y - 1, x]) { run++; if (run == 5) pen += 3; else if (run > 5) pen += 1; } else run = 1;
            }
        }
        for (int y = 0; y < size - 1; y++)
            for (int x = 0; x < size - 1; x++) {
                bool c = mod[y, x];
                if (c == mod[y, x + 1] && c == mod[y + 1, x] && c == mod[y + 1, x + 1]) pen += 3;
            }
        int dark = 0;
        for (int y = 0; y < size; y++) for (int x = 0; x < size; x++) if (mod[y, x]) dark++;
        int total = size * size;
        pen += (Math.Abs(dark * 20 - total * 10) / total) * 10;
        return pen;
    }

    private static bool IsInFinderZone(int x, int y, int size) {
        return (x < 7 && y < 7) || (x >= size - 7 && y < 7) || (x < 7 && y >= size - 7);
    }

    public class QrRenderOptions {
        public string Style = "SIDE_CARD";        // CLASSIC, SIDE_CARD, BOTTOM_CARD
        public string AccentHex = "#E31E24";      // Right/Bottom tab color
        public string LabelLine1 = "ΔΕΙΤΕ ΤΟ ΠΡΟΪΟΝ";
        public string LabelLine2 = "PRODUCT INFO";
        public bool RoundedDots = false;
        public bool TransparentBg = false;
        public string LogoPath = "";
        public double SizeMm = 30.0;              // Physical QR card height (or classic width) in mm
    }

    private static Color ParseHexColorInternal(string hex, Color fallback) {
        if (string.IsNullOrWhiteSpace(hex)) return fallback;
        string h = hex.Trim().TrimStart('#');
        if (h.Length == 6) {
            try {
                return Color.FromArgb(255,
                    Convert.ToInt32(h.Substring(0, 2), 16),
                    Convert.ToInt32(h.Substring(2, 2), 16),
                    Convert.ToInt32(h.Substring(4, 2), 16));
            } catch {}
        }
        return fallback;
    }

    private static bool IsColorDark(Color c) {
        return (0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B) < 150.0;
    }

    private static GraphicsPath CreatePartialRoundedRectPath(float x, float y, float w, float h, float rTL, float rTR, float rBR, float rBL) {
        GraphicsPath p = new GraphicsPath(FillMode.Winding);
        float maxR = Math.Min(w, h) * 0.5f;
        rTL = Math.Max(0f, Math.Min(rTL, maxR));
        rTR = Math.Max(0f, Math.Min(rTR, maxR));
        rBR = Math.Max(0f, Math.Min(rBR, maxR));
        rBL = Math.Max(0f, Math.Min(rBL, maxR));

        if (rTL > 0.01f) p.AddArc(x, y, rTL * 2f, rTL * 2f, 180f, 90f);
        else p.AddLine(x, y, x, y);

        if (rTR > 0.01f) p.AddArc(x + w - rTR * 2f, y, rTR * 2f, rTR * 2f, 270f, 90f);
        else p.AddLine(x + w, y, x + w, y);

        if (rBR > 0.01f) p.AddArc(x + w - rBR * 2f, y + h - rBR * 2f, rBR * 2f, rBR * 2f, 0f, 90f);
        else p.AddLine(x + w, y + h, x + w, y + h);

        if (rBL > 0.01f) p.AddArc(x, y + h - rBL * 2f, rBL * 2f, rBL * 2f, 90f, 90f);
        else p.AddLine(x, y + h, x, y + h);

        p.CloseFigure();
        return p;
    }

    private static Bitmap LoadLogoBitmapSafe(string logoPath) {
        if (string.IsNullOrWhiteSpace(logoPath) || !File.Exists(logoPath)) return null;
        try {
            byte[] bytes = File.ReadAllBytes(logoPath);
            using (MemoryStream ms = new MemoryStream(bytes))
            using (Image img = Image.FromStream(ms)) {
                Bitmap copy = new Bitmap(img.Width, img.Height, PixelFormat.Format32bppArgb);
                using (Graphics g = Graphics.FromImage(copy)) {
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.DrawImage(img, 0, 0, img.Width, img.Height);
                }
                return copy;
            }
        } catch { return null; }
    }

    private static GraphicsPath BuildRotatedTextPath(string text, string fontName, FontStyle style, float cx, float cy, float targetCapH, float maxSpan, float angleDeg) {
        GraphicsPath gp = new GraphicsPath(FillMode.Winding);
        if (string.IsNullOrWhiteSpace(text)) return gp;
        const float refEm = 100f;
        using (FontFamily ff = new FontFamily(fontName))
        using (StringFormat sf = StringFormat.GenericTypographic) {
            RectangleF refB;
            using (GraphicsPath refGp = new GraphicsPath(FillMode.Winding)) {
                refGp.AddString("H", ff, (int)style, refEm, new PointF(0f, 0f), sf);
                refB = refGp.GetBounds();
            }
            gp.AddString(text, ff, (int)style, refEm, new PointF(0f, 0f), sf);
            RectangleF gb = gp.GetBounds();
            if (refB.Height <= 0.01f || gb.Width <= 0.01f) return gp;

            float k = targetCapH / refB.Height;
            if (maxSpan > 1f && gb.Width * k > maxSpan) {
                k = maxSpan / gb.Width;
            }
            float gxMid = gb.X + gb.Width * 0.5f;
            float gyMid = refB.Y + refB.Height * 0.5f;

            using (Matrix m = new Matrix()) {
                m.Translate(cx, cy);
                if (Math.Abs(angleDeg) > 0.01f) m.Rotate(angleDeg);
                m.Scale(k, k);
                m.Translate(-gxMid, -gyMid);
                gp.Transform(m);
            }
        }
        return gp;
    }

    private sealed class QrCardLayout {
        public string Style;
        public float TotalW, TotalH;
        public float FramePad, InnerR, OuterR, GapW;
        public float LeftX, LeftY, LeftW, LeftH;
        public float InnerX, InnerY, InnerSize;
        public float TabX, TabY, TabW, TabH;
        public float QrDrawX, QrDrawY, QrDrawSize, ModPx;
        public float LogoBoxX, LogoBoxY, LogoBoxSize, LogoBoxR;
        public double PhysWmm, PhysHmm;
        public float CapH;
    }

    private static QrCardLayout ComputeQrLayout(QrResult qr, float refSize, QrRenderOptions opt, string caption) {
        if (opt == null) opt = new QrRenderOptions { Style = "CLASSIC" };
        string st = (opt.Style ?? "CLASSIC").ToUpperInvariant();
        double sizeMm = opt.SizeMm < 12.0 ? 30.0 : (opt.SizeMm > 200.0 ? 200.0 : opt.SizeMm);

        QrCardLayout lo = new QrCardLayout();
        lo.Style = st;

        if (st == "SIDE_CARD") {
            lo.InnerSize = refSize;
            lo.FramePad = refSize * 0.048f;
            lo.InnerR = refSize * 0.070f;
            lo.OuterR = lo.InnerR + lo.FramePad; // Concentric corner geometry!
            lo.GapW = refSize * 0.022f;
            lo.LeftX = 0f; lo.LeftY = 0f;
            lo.LeftW = lo.InnerSize + lo.FramePad * 2f;
            lo.LeftH = lo.LeftW;
            lo.InnerX = lo.FramePad;
            lo.InnerY = lo.FramePad;
            lo.TabW = refSize * 0.345f;
            lo.TabH = lo.LeftH;
            lo.TabX = lo.LeftW + lo.GapW;
            lo.TabY = 0f;
            lo.TotalW = lo.TabX + lo.TabW;
            lo.TotalH = lo.LeftH;

            float quietPx = lo.InnerSize * 0.072f;
            lo.QrDrawX = lo.InnerX + quietPx;
            lo.QrDrawY = lo.InnerY + quietPx;
            lo.QrDrawSize = lo.InnerSize - quietPx * 2f;
            lo.ModPx = lo.QrDrawSize / qr.Size;

            lo.PhysHmm = sizeMm;
            lo.PhysWmm = sizeMm * (lo.TotalW / lo.TotalH);
        }
        else if (st == "BOTTOM_CARD") {
            lo.InnerSize = refSize;
            lo.FramePad = refSize * 0.048f;
            lo.InnerR = refSize * 0.070f;
            lo.OuterR = lo.InnerR + lo.FramePad;
            lo.GapW = refSize * 0.022f;
            lo.LeftX = 0f; lo.LeftY = 0f;
            lo.LeftW = lo.InnerSize + lo.FramePad * 2f;
            lo.LeftH = lo.LeftW;
            lo.InnerX = lo.FramePad;
            lo.InnerY = lo.FramePad;
            lo.TabX = 0f;
            lo.TabY = lo.LeftH + lo.GapW;
            lo.TabW = lo.LeftW;
            lo.TabH = refSize * 0.285f;
            lo.TotalW = lo.LeftW;
            lo.TotalH = lo.TabY + lo.TabH;

            float quietPx = lo.InnerSize * 0.072f;
            lo.QrDrawX = lo.InnerX + quietPx;
            lo.QrDrawY = lo.InnerY + quietPx;
            lo.QrDrawSize = lo.InnerSize - quietPx * 2f;
            lo.ModPx = lo.QrDrawSize / qr.Size;

            lo.PhysWmm = sizeMm;
            lo.PhysHmm = sizeMm * (lo.TotalH / lo.TotalW);
        }
        else { // CLASSIC
            const int quiet = 4;
            int totalMod = qr.Size + quiet * 2;
            lo.CapH = string.IsNullOrWhiteSpace(caption) ? 0f : Math.Max(refSize * 0.095f, 24f);
            lo.TotalW = refSize;
            lo.TotalH = refSize + lo.CapH;
            lo.ModPx = refSize / totalMod;
            lo.QrDrawX = quiet * lo.ModPx;
            lo.QrDrawY = quiet * lo.ModPx;
            lo.QrDrawSize = qr.Size * lo.ModPx;

            lo.PhysWmm = sizeMm;
            lo.PhysHmm = sizeMm * (lo.TotalH / lo.TotalW);
        }

        // Optional center logo badge (20% of QR area — safe with ECC Q/H)
        lo.LogoBoxSize = lo.QrDrawSize * 0.22f;
        lo.LogoBoxX = lo.QrDrawX + (lo.QrDrawSize - lo.LogoBoxSize) * 0.5f;
        lo.LogoBoxY = lo.QrDrawY + (lo.QrDrawSize - lo.LogoBoxSize) * 0.5f;
        lo.LogoBoxR = lo.LogoBoxSize * 0.18f;
        return lo;
    }

    public static string GetQrPhysicalDimsText(QrResult qr, QrRenderOptions opt, string caption) {
        QrCardLayout lo = ComputeQrLayout(qr, 500f, opt, caption);
        return string.Format(CultureInfo.InvariantCulture, "{0:0.0} × {1:0.0} mm", lo.PhysWmm, lo.PhysHmm);
    }

    public static Bitmap RenderQrBitmap(QrResult qr, int pxSize, Color fg, Color bg, QrRenderOptions opt, string caption) {
        if (opt == null) opt = new QrRenderOptions { Style = "CLASSIC" };
        QrCardLayout lo = ComputeQrLayout(qr, (float)pxSize, opt, caption);
        int w = Math.Max(32, (int)Math.Ceiling(lo.TotalW));
        int h = Math.Max(32, (int)Math.Ceiling(lo.TotalH));
        Color accentCol = ParseHexColorInternal(opt.AccentHex, fg);
        Color tabTextCol = IsColorDark(accentCol) ? Color.White : Color.Black;
        string lblFont = PickLabelBoldFontName();
        Bitmap logoBmp = LoadLogoBitmapSafe(opt.LogoPath);

        Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        bmp.SetResolution(300f, 300f);
        try {
            using (Graphics g = Graphics.FromImage(bmp)) {
                bool isCard = (lo.Style == "SIDE_CARD" || lo.Style == "BOTTOM_CARD");
                g.Clear((isCard || opt.TransparentBg) ? Color.Transparent : bg);

                using (SolidBrush fgBrush = new SolidBrush(fg))
                using (SolidBrush bgBrush = new SolidBrush(bg))
                using (SolidBrush accBrush = new SolidBrush(accentCol))
                using (SolidBrush txtBrush = new SolidBrush(tabTextCol)) {
                    if (lo.Style == "SIDE_CARD") {
                        g.SmoothingMode = SmoothingMode.HighQuality;
                        using (GraphicsPath leftP = CreatePartialRoundedRectPath(lo.LeftX, lo.LeftY, lo.LeftW, lo.LeftH, lo.OuterR, 0f, 0f, lo.OuterR))
                        using (GraphicsPath innerP = CreatePartialRoundedRectPath(lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerSize, lo.InnerR, lo.InnerR, lo.InnerR, lo.InnerR)) {
                            if (opt.TransparentBg) {
                                using (Region rgn = new Region(leftP)) {
                                    rgn.Exclude(innerP);
                                    g.FillRegion(fgBrush, rgn);
                                }
                            } else {
                                g.FillPath(fgBrush, leftP);
                                g.FillPath(bgBrush, innerP);
                                g.FillRectangle(bgBrush, lo.LeftW, 0f, lo.GapW, lo.LeftH);
                            }
                        }
                        using (GraphicsPath tabP = CreatePartialRoundedRectPath(lo.TabX, lo.TabY, lo.TabW, lo.TabH, 0f, lo.OuterR, lo.OuterR, 0f))
                            g.FillPath(accBrush, tabP);

                        string l1 = (opt.LabelLine1 ?? "").Trim();
                        string l2 = (opt.LabelLine2 ?? "").Trim();
                        bool has1 = l1.Length > 0, has2 = l2.Length > 0;
                        float tabMidX = lo.TabX + lo.TabW * 0.5f;
                        float tabMidY = lo.TabY + lo.TabH * 0.5f;
                        float maxSpan = lo.TabH - lo.OuterR * 1.45f;

                        if (has1 && has2) {
                            using (GraphicsPath p1 = BuildRotatedTextPath(l1, lblFont, FontStyle.Bold, tabMidX - lo.TabW * 0.175f, tabMidY, lo.TabW * 0.215f, maxSpan, -90f))
                                g.FillPath(txtBrush, p1);
                            using (GraphicsPath p2 = BuildRotatedTextPath(l2, lblFont, FontStyle.Regular, tabMidX + lo.TabW * 0.185f, tabMidY, lo.TabW * 0.165f, maxSpan, -90f))
                                g.FillPath(txtBrush, p2);
                        } else if (has1 || has2) {
                            string single = has1 ? l1 : l2;
                            using (GraphicsPath p1 = BuildRotatedTextPath(single, lblFont, FontStyle.Bold, tabMidX, tabMidY, lo.TabW * 0.25f, maxSpan, -90f))
                                g.FillPath(txtBrush, p1);
                        }
                    }
                    else if (lo.Style == "BOTTOM_CARD") {
                        g.SmoothingMode = SmoothingMode.HighQuality;
                        using (GraphicsPath topP = CreatePartialRoundedRectPath(lo.LeftX, lo.LeftY, lo.LeftW, lo.LeftH, lo.OuterR, lo.OuterR, 0f, 0f))
                        using (GraphicsPath innerP = CreatePartialRoundedRectPath(lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerSize, lo.InnerR, lo.InnerR, lo.InnerR, lo.InnerR)) {
                            if (opt.TransparentBg) {
                                using (Region rgn = new Region(topP)) {
                                    rgn.Exclude(innerP);
                                    g.FillRegion(fgBrush, rgn);
                                }
                            } else {
                                g.FillPath(fgBrush, topP);
                                g.FillPath(bgBrush, innerP);
                                g.FillRectangle(bgBrush, 0f, lo.LeftH, lo.LeftW, lo.GapW);
                            }
                        }
                        using (GraphicsPath tabP = CreatePartialRoundedRectPath(lo.TabX, lo.TabY, lo.TabW, lo.TabH, 0f, 0f, lo.OuterR, lo.OuterR))
                            g.FillPath(accBrush, tabP);

                        string l1 = (opt.LabelLine1 ?? "").Trim();
                        string l2 = (opt.LabelLine2 ?? "").Trim();
                        bool has1 = l1.Length > 0, has2 = l2.Length > 0;
                        float tabMidX = lo.TabX + lo.TabW * 0.5f;
                        float tabMidY = lo.TabY + lo.TabH * 0.5f;
                        float maxSpan = lo.TabW - lo.OuterR * 1.4f;

                        if (has1 && has2) {
                            using (GraphicsPath p1 = BuildRotatedTextPath(l1, lblFont, FontStyle.Bold, tabMidX, tabMidY - lo.TabH * 0.185f, lo.TabH * 0.27f, maxSpan, 0f))
                                g.FillPath(txtBrush, p1);
                            using (GraphicsPath p2 = BuildRotatedTextPath(l2, lblFont, FontStyle.Regular, tabMidX, tabMidY + lo.TabH * 0.205f, lo.TabH * 0.20f, maxSpan, 0f))
                                g.FillPath(txtBrush, p2);
                        } else if (has1 || has2) {
                            string single = has1 ? l1 : l2;
                            using (GraphicsPath p1 = BuildRotatedTextPath(single, lblFont, FontStyle.Bold, tabMidX, tabMidY, lo.TabH * 0.32f, maxSpan, 0f))
                                g.FillPath(txtBrush, p1);
                        }
                    }

                    // Draw QR modules
                    g.SmoothingMode = opt.RoundedDots ? SmoothingMode.HighQuality : SmoothingMode.None;
                    g.PixelOffsetMode = PixelOffsetMode.Half;
                    for (int y = 0; y < qr.Size; y++)
                        for (int x = 0; x < qr.Size; x++) {
                            if (!qr.Modules[y, x]) continue;
                            float rx = lo.QrDrawX + x * lo.ModPx, ry = lo.QrDrawY + y * lo.ModPx;
                            if (opt.RoundedDots && !IsInFinderZone(x, y, qr.Size)) {
                                float pad = lo.ModPx * 0.08f;
                                g.FillEllipse(fgBrush, rx + pad, ry + pad, lo.ModPx - pad * 2f, lo.ModPx - pad * 2f);
                            } else {
                                g.FillRectangle(fgBrush, rx, ry, lo.ModPx + 0.35f, lo.ModPx + 0.35f);
                            }
                        }

                    // Optional center logo badge
                    if (logoBmp != null) {
                        g.SmoothingMode = SmoothingMode.HighQuality;
                        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        using (GraphicsPath lp = CreatePartialRoundedRectPath(lo.LogoBoxX, lo.LogoBoxY, lo.LogoBoxSize, lo.LogoBoxSize, lo.LogoBoxR, lo.LogoBoxR, lo.LogoBoxR, lo.LogoBoxR))
                            g.FillPath(bgBrush, lp);
                        float pad = lo.LogoBoxSize * 0.13f;
                        float avail = lo.LogoBoxSize - pad * 2f;
                        float ratio = Math.Min(avail / logoBmp.Width, avail / logoBmp.Height);
                        float dw = logoBmp.Width * ratio, dh = logoBmp.Height * ratio;
                        g.DrawImage(logoBmp, lo.LogoBoxX + (lo.LogoBoxSize - dw) * 0.5f, lo.LogoBoxY + (lo.LogoBoxSize - dh) * 0.5f, dw, dh);
                    }

                    if (!isCard && lo.CapH > 0) {
                        g.SmoothingMode = SmoothingMode.HighQuality;
                        using (GraphicsPath capGp = BuildRotatedTextPath(caption.Trim(), lblFont, FontStyle.Bold, lo.TotalW * 0.5f, lo.TotalW + lo.CapH * 0.48f, lo.CapH * 0.42f, lo.TotalW * 0.9f, 0f))
                            g.FillPath(fgBrush, capGp);
                    }
                }
            }
        } finally {
            if (logoBmp != null) logoBmp.Dispose();
        }
        return bmp;
    }

    public static Bitmap RenderQrBitmap(QrResult qr, int pxSize, Color fg, Color bg, bool roundedDots, string caption, bool transparentBg) {
        return RenderQrBitmap(qr, pxSize, fg, bg, new QrRenderOptions { Style = "CLASSIC", RoundedDots = roundedDots, TransparentBg = transparentBg }, caption);
    }

    public static string RenderQrSvg(QrResult qr, string fgHex, string bgHex, QrRenderOptions opt, string caption) {
        if (opt == null) opt = new QrRenderOptions { Style = "CLASSIC" };
        QrCardLayout lo = ComputeQrLayout(qr, 500f, opt, caption);
        bool isCard = (lo.Style == "SIDE_CARD" || lo.Style == "BOTTOM_CARD");
        string accHex = string.IsNullOrWhiteSpace(opt.AccentHex) ? fgHex : opt.AccentHex.Trim();
        Color accCol = ParseHexColorInternal(accHex, Color.Black);
        string tabTextHex = IsColorDark(accCol) ? "#FFFFFF" : "#000000";
        string lblFont = PickLabelBoldFontName();
        Bitmap logoBmp = LoadLogoBitmapSafe(opt.LogoPath);

        StringBuilder sb = new StringBuilder(16384);
        try {
            sb.AppendLine("<?xml version=\"1.0\" encoding=\"UTF-8\"?>");
            sb.AppendLine("<!-- Print-Ready Vector QR Card | Outlined Vector Text (Zero Font Dependencies) -->");
            sb.AppendLine("<!-- Generated by PC Manager & Tools | created by Nilly graphics (Sotiris Christos) | https://nillygraphics.com/ -->");
            sb.AppendFormat(CultureInfo.InvariantCulture,
                "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 {0:0.##} {1:0.##}\" width=\"{2:0.##}mm\" height=\"{3:0.##}mm\" data-style=\"{4}\">\n",
                lo.TotalW, lo.TotalH, lo.PhysWmm, lo.PhysHmm, System.Security.SecurityElement.Escape(lo.Style));

            if (lo.Style == "SIDE_CARD") {
                using (GraphicsPath leftP = CreatePartialRoundedRectPath(lo.LeftX, lo.LeftY, lo.LeftW, lo.LeftH, lo.OuterR, 0f, 0f, lo.OuterR))
                using (GraphicsPath innerP = CreatePartialRoundedRectPath(lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerSize, lo.InnerR, lo.InnerR, lo.InnerR, lo.InnerR)) {
                    if (opt.TransparentBg) {
                        sb.AppendFormat("  <path id=\"qr-frame\" fill=\"{0}\" fill-rule=\"evenodd\" d=\"{1} {2}\"/>\n", fgHex, GraphicsPathToSvgD(leftP), GraphicsPathToSvgD(innerP));
                    } else {
                        sb.AppendFormat("  <path id=\"qr-frame\" fill=\"{0}\" d=\"{1}\"/>\n", fgHex, GraphicsPathToSvgD(leftP));
                        sb.AppendFormat(CultureInfo.InvariantCulture,
                            "  <rect id=\"qr-inner-bg\" x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{2:0.##}\" rx=\"{3:0.##}\" ry=\"{3:0.##}\" fill=\"{4}\"/>\n",
                            lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerR, bgHex);
                        sb.AppendFormat(CultureInfo.InvariantCulture,
                            "  <rect id=\"divider-gap\" x=\"{0:0.##}\" y=\"0\" width=\"{1:0.##}\" height=\"{2:0.##}\" fill=\"{3}\"/>\n",
                            lo.LeftW, lo.GapW, lo.LeftH, bgHex);
                    }
                }
                using (GraphicsPath tabP = CreatePartialRoundedRectPath(lo.TabX, lo.TabY, lo.TabW, lo.TabH, 0f, lo.OuterR, lo.OuterR, 0f))
                    sb.AppendFormat("  <path id=\"label-tab\" fill=\"{0}\" d=\"{1}\"/>\n", accHex, GraphicsPathToSvgD(tabP));

                string l1 = (opt.LabelLine1 ?? "").Trim();
                string l2 = (opt.LabelLine2 ?? "").Trim();
                bool has1 = l1.Length > 0, has2 = l2.Length > 0;
                float tabMidX = lo.TabX + lo.TabW * 0.5f, tabMidY = lo.TabY + lo.TabH * 0.5f;
                float maxSpan = lo.TabH - lo.OuterR * 1.45f;
                sb.AppendFormat("  <g id=\"tab-text-outlined\" fill=\"{0}\">\n", tabTextHex);
                if (has1 && has2) {
                    using (GraphicsPath p1 = BuildRotatedTextPath(l1, lblFont, FontStyle.Bold, tabMidX - lo.TabW * 0.175f, tabMidY, lo.TabW * 0.215f, maxSpan, -90f))
                        sb.AppendFormat("    <path d=\"{0}\"/>\n", GraphicsPathToSvgD(p1));
                    using (GraphicsPath p2 = BuildRotatedTextPath(l2, lblFont, FontStyle.Regular, tabMidX + lo.TabW * 0.185f, tabMidY, lo.TabW * 0.165f, maxSpan, -90f))
                        sb.AppendFormat("    <path d=\"{0}\"/>\n", GraphicsPathToSvgD(p2));
                } else if (has1 || has2) {
                    string single = has1 ? l1 : l2;
                    using (GraphicsPath p1 = BuildRotatedTextPath(single, lblFont, FontStyle.Bold, tabMidX, tabMidY, lo.TabW * 0.25f, maxSpan, -90f))
                        sb.AppendFormat("    <path d=\"{0}\"/>\n", GraphicsPathToSvgD(p1));
                }
                sb.AppendLine("  </g>");
            }
            else if (lo.Style == "BOTTOM_CARD") {
                using (GraphicsPath topP = CreatePartialRoundedRectPath(lo.LeftX, lo.LeftY, lo.LeftW, lo.LeftH, lo.OuterR, lo.OuterR, 0f, 0f))
                using (GraphicsPath innerP = CreatePartialRoundedRectPath(lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerSize, lo.InnerR, lo.InnerR, lo.InnerR, lo.InnerR)) {
                    if (opt.TransparentBg) {
                        sb.AppendFormat("  <path id=\"qr-frame\" fill=\"{0}\" fill-rule=\"evenodd\" d=\"{1} {2}\"/>\n", fgHex, GraphicsPathToSvgD(topP), GraphicsPathToSvgD(innerP));
                    } else {
                        sb.AppendFormat("  <path id=\"qr-frame\" fill=\"{0}\" d=\"{1}\"/>\n", fgHex, GraphicsPathToSvgD(topP));
                        sb.AppendFormat(CultureInfo.InvariantCulture,
                            "  <rect id=\"qr-inner-bg\" x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{2:0.##}\" rx=\"{3:0.##}\" ry=\"{3:0.##}\" fill=\"{4}\"/>\n",
                            lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerR, bgHex);
                        sb.AppendFormat(CultureInfo.InvariantCulture,
                            "  <rect id=\"divider-gap\" x=\"0\" y=\"{0:0.##}\" width=\"{1:0.##}\" height=\"{2:0.##}\" fill=\"{3}\"/>\n",
                            lo.LeftH, lo.LeftW, lo.GapW, bgHex);
                    }
                }
                using (GraphicsPath tabP = CreatePartialRoundedRectPath(lo.TabX, lo.TabY, lo.TabW, lo.TabH, 0f, 0f, lo.OuterR, lo.OuterR))
                    sb.AppendFormat("  <path id=\"label-tab\" fill=\"{0}\" d=\"{1}\"/>\n", accHex, GraphicsPathToSvgD(tabP));

                string l1 = (opt.LabelLine1 ?? "").Trim();
                string l2 = (opt.LabelLine2 ?? "").Trim();
                bool has1 = l1.Length > 0, has2 = l2.Length > 0;
                float tabMidX = lo.TabX + lo.TabW * 0.5f, tabMidY = lo.TabY + lo.TabH * 0.5f;
                float maxSpan = lo.TabW - lo.OuterR * 1.4f;
                sb.AppendFormat("  <g id=\"tab-text-outlined\" fill=\"{0}\">\n", tabTextHex);
                if (has1 && has2) {
                    using (GraphicsPath p1 = BuildRotatedTextPath(l1, lblFont, FontStyle.Bold, tabMidX, tabMidY - lo.TabH * 0.185f, lo.TabH * 0.27f, maxSpan, 0f))
                        sb.AppendFormat("    <path d=\"{0}\"/>\n", GraphicsPathToSvgD(p1));
                    using (GraphicsPath p2 = BuildRotatedTextPath(l2, lblFont, FontStyle.Regular, tabMidX, tabMidY + lo.TabH * 0.205f, lo.TabH * 0.20f, maxSpan, 0f))
                        sb.AppendFormat("    <path d=\"{0}\"/>\n", GraphicsPathToSvgD(p2));
                } else if (has1 || has2) {
                    string single = has1 ? l1 : l2;
                    using (GraphicsPath p1 = BuildRotatedTextPath(single, lblFont, FontStyle.Bold, tabMidX, tabMidY, lo.TabH * 0.32f, maxSpan, 0f))
                        sb.AppendFormat("    <path d=\"{0}\"/>\n", GraphicsPathToSvgD(p1));
                }
                sb.AppendLine("  </g>");
            }
            else if (!opt.TransparentBg) {
                sb.AppendFormat("  <rect width=\"100%\" height=\"100%\" fill=\"{0}\"/>\n", bgHex);
            }

            sb.AppendFormat("  <g id=\"qr-modules\" fill=\"{0}\" shape-rendering=\"{1}\">\n", fgHex, opt.RoundedDots ? "geometricPrecision" : "crispEdges");
            for (int y = 0; y < qr.Size; y++)
                for (int x = 0; x < qr.Size; x++) {
                    if (!qr.Modules[y, x]) continue;
                    float rx = lo.QrDrawX + x * lo.ModPx, ry = lo.QrDrawY + y * lo.ModPx;
                    if (opt.RoundedDots && !IsInFinderZone(x, y, qr.Size))
                        sb.AppendFormat(CultureInfo.InvariantCulture, "    <circle cx=\"{0:0.##}\" cy=\"{1:0.##}\" r=\"{2:0.##}\"/>\n", rx + lo.ModPx * 0.5f, ry + lo.ModPx * 0.5f, lo.ModPx * 0.43f);
                    else
                        sb.AppendFormat(CultureInfo.InvariantCulture, "    <rect x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{2:0.##}\"/>\n", rx, ry, lo.ModPx + 0.08f);
                }
            sb.AppendLine("  </g>");

            if (logoBmp != null) {
                sb.AppendFormat(CultureInfo.InvariantCulture,
                    "  <rect id=\"logo-badge\" x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{2:0.##}\" rx=\"{3:0.##}\" ry=\"{3:0.##}\" fill=\"{4}\"/>\n",
                    lo.LogoBoxX, lo.LogoBoxY, lo.LogoBoxSize, lo.LogoBoxR, bgHex);
                using (MemoryStream ms = new MemoryStream()) {
                    logoBmp.Save(ms, ImageFormat.Png);
                    string b64 = Convert.ToBase64String(ms.ToArray());
                    float pad = lo.LogoBoxSize * 0.13f;
                    float avail = lo.LogoBoxSize - pad * 2f;
                    float ratio = Math.Min(avail / logoBmp.Width, avail / logoBmp.Height);
                    float dw = logoBmp.Width * ratio, dh = logoBmp.Height * ratio;
                    sb.AppendFormat(CultureInfo.InvariantCulture,
                        "  <image id=\"center-logo\" x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{3:0.##}\" href=\"data:image/png;base64,{4}\"/>\n",
                        lo.LogoBoxX + (lo.LogoBoxSize - dw) * 0.5f, lo.LogoBoxY + (lo.LogoBoxSize - dh) * 0.5f, dw, dh, b64);
                }
            }

            if (!isCard && lo.CapH > 0) {
                using (GraphicsPath capGp = BuildRotatedTextPath(caption.Trim(), lblFont, FontStyle.Bold, lo.TotalW * 0.5f, lo.TotalW + lo.CapH * 0.48f, lo.CapH * 0.42f, lo.TotalW * 0.9f, 0f)) {
                    string dAttr = GraphicsPathToSvgD(capGp);
                    if (!string.IsNullOrEmpty(dAttr))
                        sb.AppendFormat("  <path id=\"caption-outlined\" fill=\"{0}\" d=\"{1}\"/>\n", fgHex, dAttr);
                }
            }
            sb.AppendLine("</svg>");
        } finally {
            if (logoBmp != null) logoBmp.Dispose();
        }
        return sb.ToString();
    }

    public static string RenderQrSvg(QrResult qr, string fgHex, string bgHex, bool roundedDots, string caption, bool transparentBg) {
        return RenderQrSvg(qr, fgHex, bgHex, new QrRenderOptions { Style = "CLASSIC", RoundedDots = roundedDots, TransparentBg = transparentBg }, caption);
    }

    // =========================================================================
    // 2. 9 ISO/GS1 RETAIL & PACKAGING BARCODES:
    //    EAN-13, EAN-8, ITF-14, UPC-A, UPC-E, ISBN-13, ISSN, CODE128 (B/C), CODE39
    // =========================================================================
    private static readonly string[] EanL = { "0001101","0011001","0010011","0111101","0100011","0110001","0101111","0111011","0110111","0001011" };
    private static readonly string[] EanG = { "0100111","0110011","0011011","0100001","0111101","0111001","0000101","0010001","0001001","0010111" }; // fixed index 4 below!
    private static readonly string[] EanGFixed = { "0100111","0110011","0011011","0100001","0011101","0111001","0000101","0010001","0001001","0010111" };
    private static readonly string[] EanR = { "1110010","1100110","1101100","1000010","1011100","1001110","1010000","1000100","1001000","1110100" };
    private static readonly string[] EanParity = { "LLLLLL","LLGLGG","LLGGLG","LLGGGL","LGLLGG","LGGLLG","LGGGLL","LGLGLG","LGLGGL","LGGLGL" };
    private static readonly string[] UpcEParity0 = { "EEEOOO","EEOEOO","EEOOEO","EEOOOE","EOEEOO","EOOEEO","EOOOEE","EOEOEO","EOEOOE","EOOEOE" };
    private static readonly string[] ItfDigits = { "NNWWN","WNNNW","NWNNW","WWNNN","NNWNW","WNWNN","NWWNN","NNNWW","WNNWN","NWNWN" };

    private static readonly string[] Code128Patterns = {
        "11011001100","11001101100","11001100110","10010011000","10010001100","10001001100","10011001000","10011000100","10001100100","11001001000",
        "11001000100","11000100100","10110011100","10011011100","10011001110","10111001100","10011101100","10011100110","11001110010","11001011100",
        "11001001110","11011100100","11001110100","11101101110","11101001100","11100101100","11100100110","11101100100","11100110100","11100110010",
        "11011011000","11011000110","11000110110","10100011000","10001011000","10001000110","10110001000","10001101000","10001100010","11010001000",
        "11000101000","11000100010","10110111000","10110001110","10001101110","10111011000","10111000110","10001110110","11101110110","11010001110",
        "11000101110","11011101000","11011100010","11011101110","11101011000","11101000110","11100010110","11101101000","11101100010","11100011010",
        "11101111010","11001000010","11110001010","10100110000","10100001100","10010110000","10010000110","10000101100","10000100110","10110010000",
        "10110000100","10011010000","10011000010","10000110100","10000110010","11000010010","11001010000","11110111010","11000010100","10001111010",
        "10100111100","10010111100","10010011110","10111100100","10011110100","10011110010","11110100100","11110010100","11110010010","11011011110",
        "11011110110","11110110110","10101111000","10100011110","10001011110","10111101000","10111100010","11110101000","11110100010","10111011110",
        "10111101110","11101011110","11110101110","11010000100","11010010000","11010011100","1100011101011"
    };

    private static readonly Dictionary<char, string> Code39Map = new Dictionary<char, string> {
        {'0',"nnnwwnwnn"},{'1',"wnnwnnnnw"},{'2',"nnwwnnnnw"},{'3',"wnwwnnnnn"},{'4',"nnnwwnnnw"},
        {'5',"wnnwwnnnn"},{'6',"nnwwwnnnn"},{'7',"nnnwnnwnw"},{'8',"wnnwnnwnn"},{'9',"nnwwnnwnn"},
        {'A',"wnnnnwnnw"},{'B',"nnwnnwnnw"},{'C',"wnwnnwnnn"},{'D',"nnnnwwnnw"},{'E',"wnnnwwnnn"},
        {'F',"nnwnwwnnn"},{'G',"nnnnnwwnw"},{'H',"wnnnnwwnn"},{'I',"nnwnnwwnn"},{'J',"nnnnwwwnn"},
        {'K',"wnnnnnnww"},{'L',"nnwnnnnww"},{'M',"wnwnnnnwn"},{'N',"nnnnwnnww"},{'O',"wnnnwnnwn"},
        {'P',"nnwnwnnwn"},{'Q',"nnnnnnwww"},{'R',"wnnnnnwwn"},{'S',"nnwnnnwwn"},{'T',"nnnnwnwwn"},
        {'U',"wwnnnnnnw"},{'V',"nwwnnnnnw"},{'W',"wwwnnnnnn"},{'X',"nwnnwnnnw"},{'Y',"wwnnwnnnn"},
        {'Z',"nwwnwnnnn"},{'-',"nwnnnnwnw"},{'.',"wwnnnnwnn"},{' ',"nwwnnnwnn"},{'$',"nwnwnwnnn"},
        {'/',"nwnwnnnwn"},{'+',"nwnnnwnwn"},{'%',"nnnwnwnwn"},{'*',"nwnnwnwnn"}
    };

    public class BarcodeResult {
        public string Format;
        public string Bits;
        public string NormalizedText;
        public string HumanText;
        public string TopHeader;   // e.g. "ISBN 978-..." or "ISSN 1234-5679"
        public bool[] GuardMask;
        public int QuietLeft;
        public int QuietRight;
        public bool BearerBox;     // GS1 carton frame for ITF-14
    }

    public static BarcodeResult EncodeBarcode(string input, string format) {
        if (input == null) input = "";
        input = input.Trim();
        format = (format ?? "EAN13").ToUpperInvariant();

        if (format == "EAN13" || format == "ISBN13" || format == "ISSN") {
            string topHeader = null;
            string digits;
            if (format == "ISBN13") {
                digits = ExtractDigits(input);
                if (digits.Length < 12 || digits.Length > 13 || (!digits.StartsWith("978") && !digits.StartsWith("979")))
                    throw new InvalidOperationException("Το ISBN-13 ξεκινά με 978 ή 979 και θέλει 12 ψηφία (ή 13 με check digit). Π.χ. 978-960-123-456");
                int chk = CalcGs1Check(digits.Substring(0, 12));
                if (digits.Length == 13 && (digits[12] - '0') != chk)
                    throw new InvalidOperationException("Λάθος 13ο ψηφίο ISBN-13! Το σωστό είναι: " + chk);
                string full = digits.Substring(0, 12) + chk;
                topHeader = "ISBN " + full.Substring(0,3) + "-" + full.Substring(3,3) + "-" + full.Substring(6,3) + "-" + full.Substring(9,3) + "-" + full[12];
                digits = full;
            }
            else if (format == "ISSN") {
                string cleaned = input.ToUpperInvariant().Replace("-", "").Replace(" ", "");
                if (cleaned.StartsWith("977") && cleaned.Length >= 12) {
                    digits = ExtractDigits(cleaned);
                    int chk = CalcGs1Check(digits.Substring(0, 12));
                    digits = digits.Substring(0, 12) + chk;
                    string issn7 = digits.Substring(3, 7);
                    topHeader = "ISSN " + issn7.Substring(0,4) + "-" + issn7.Substring(4,3) + CalcIssnCheckChar(issn7);
                } else {
                    if (cleaned.Length < 7 || cleaned.Length > 8)
                        throw new InvalidOperationException("Το ISSN θέλει 7 ή 8 χαρακτήρες (π.χ. 1234-5679 ή 977...).");
                    string issn7 = cleaned.Substring(0, 7);
                    foreach (char ch in issn7) if (ch < '0' || ch > '9') throw new InvalidOperationException("Τα πρώτα 7 ψηφία του ISSN πρέπει να είναι αριθμοί.");
                    char issnChk = CalcIssnCheckChar(issn7);
                    if (cleaned.Length == 8 && cleaned[7] != issnChk)
                        throw new InvalidOperationException("Λάθος 8ος χαρακτήρας ISSN! Ο σωστός είναι: " + issnChk);
                    string ean12 = "977" + issn7 + "00";
                    digits = ean12 + CalcGs1Check(ean12);
                    topHeader = "ISSN " + issn7.Substring(0,4) + "-" + issn7.Substring(4,3) + issnChk;
                }
            }
            else {
                digits = ExtractDigits(input);
                if (digits.Length < 12 || digits.Length > 13)
                    throw new InvalidOperationException("Το EAN-13 θέλει 12 ψηφία (υπολογίζει αυτόματα το 13ο) ή 13 ψηφία. Π.χ. 520123456789");
                int chk = CalcGs1Check(digits.Substring(0, 12));
                if (digits.Length == 13 && (digits[12] - '0') != chk)
                    throw new InvalidOperationException("Λάθος 13ο ψηφίο ελέγχου! Για αυτά τα 12 ψηφία το σωστό είναι: " + chk);
                digits = digits.Substring(0, 12) + chk;
            }

            StringBuilder bits = new StringBuilder(95);
            List<bool> guard = new List<bool>(95);
            AppendSeg(bits, guard, "101", true);
            string par = EanParity[digits[0] - '0'];
            for (int i = 1; i <= 6; i++) {
                int d = digits[i] - '0';
                AppendSeg(bits, guard, par[i - 1] == 'L' ? EanL[d] : EanGFixed[d], false);
            }
            AppendSeg(bits, guard, "01010", true);
            for (int i = 7; i <= 12; i++) AppendSeg(bits, guard, EanR[digits[i] - '0'], false);
            AppendSeg(bits, guard, "101", true);

            return new BarcodeResult {
                Format = format, Bits = bits.ToString(), NormalizedText = digits,
                HumanText = digits[0] + "   " + digits.Substring(1,6) + "   " + digits.Substring(7,6),
                TopHeader = topHeader, GuardMask = guard.ToArray(), QuietLeft = 11, QuietRight = 7, BearerBox = false
            };
        }
        else if (format == "EAN8") {
            string digits = ExtractDigits(input);
            if (digits.Length < 7 || digits.Length > 8)
                throw new InvalidOperationException("Το EAN-8 θέλει 7 ψηφία (υπολογίζει αυτόματα το 8ο) ή 8 ψηφία. Π.χ. 5201234");
            int chk = CalcGs1Check(digits.Substring(0, 7));
            if (digits.Length == 8 && (digits[7] - '0') != chk)
                throw new InvalidOperationException("Λάθος 8ο ψηφίο EAN-8! Το σωστό είναι: " + chk);
            string full = digits.Substring(0, 7) + chk;

            StringBuilder bits = new StringBuilder(67);
            List<bool> guard = new List<bool>(67);
            AppendSeg(bits, guard, "101", true);
            for (int i = 0; i < 4; i++) AppendSeg(bits, guard, EanL[full[i] - '0'], false);
            AppendSeg(bits, guard, "01010", true);
            for (int i = 4; i < 8; i++) AppendSeg(bits, guard, EanR[full[i] - '0'], false);
            AppendSeg(bits, guard, "101", true);

            return new BarcodeResult {
                Format = "EAN8", Bits = bits.ToString(), NormalizedText = full,
                HumanText = full.Substring(0,4) + "   " + full.Substring(4,4),
                GuardMask = guard.ToArray(), QuietLeft = 7, QuietRight = 7, BearerBox = false
            };
        }
        else if (format == "UPCA") {
            string digits = ExtractDigits(input);
            if (digits.Length < 11 || digits.Length > 12)
                throw new InvalidOperationException("Το UPC-A θέλει 11 ψηφία (υπολογίζει αυτόματα το 12ο) ή 12 ψηφία. Π.χ. 03600029145");
            int chk = CalcGs1Check(digits.Substring(0, 11));
            if (digits.Length == 12 && (digits[11] - '0') != chk)
                throw new InvalidOperationException("Λάθος 12ο ψηφίο UPC-A! Το σωστό είναι: " + chk);
            string full = digits.Substring(0, 11) + chk;

            StringBuilder bits = new StringBuilder(95);
            List<bool> guard = new List<bool>(95);
            AppendSeg(bits, guard, "101", true);
            for (int i = 0; i < 6; i++) AppendSeg(bits, guard, EanL[full[i] - '0'], i == 0);
            AppendSeg(bits, guard, "01010", true);
            for (int i = 6; i < 12; i++) AppendSeg(bits, guard, EanR[full[i] - '0'], i == 11);
            AppendSeg(bits, guard, "101", true);

            return new BarcodeResult {
                Format = "UPCA", Bits = bits.ToString(), NormalizedText = full,
                HumanText = full[0] + "  " + full.Substring(1,5) + "   " + full.Substring(6,5) + "  " + full[11],
                GuardMask = guard.ToArray(), QuietLeft = 9, QuietRight = 9, BearerBox = false
            };
        }
        else if (format == "UPCE") {
            string digits = ExtractDigits(input);
            char ns; string core6; int givenChk = -1;
            if (digits.Length == 6) { ns = '0'; core6 = digits; }
            else if (digits.Length == 7) { ns = digits[0]; core6 = digits.Substring(1, 6); }
            else if (digits.Length == 8) { ns = digits[0]; core6 = digits.Substring(1, 6); givenChk = digits[7] - '0'; }
            else throw new InvalidOperationException("Το UPC-E θέλει 6 ψηφία (π.χ. 425261) ή 7/8 ψηφία ξεκινώντας με 0 ή 1 (π.χ. 04252614).");

            if (ns != '0' && ns != '1') throw new InvalidOperationException("Το πρώτο ψηφίο του UPC-E πρέπει να είναι 0 ή 1.");
            string upca11 = ExpandUpcETo11(ns, core6);
            int chk = CalcGs1Check(upca11);
            if (givenChk != -1 && givenChk != chk)
                throw new InvalidOperationException("Λάθος ψηφίο ελέγχου UPC-E! Το σωστό 8ο ψηφίο είναι: " + chk);
            string full = ns + core6 + chk;

            StringBuilder bits = new StringBuilder(51);
            List<bool> guard = new List<bool>(51);
            AppendSeg(bits, guard, "101", true);
            string par = UpcEParity0[chk];
            for (int i = 0; i < 6; i++) {
                bool useEven = (par[i] == 'E') ^ (ns == '1');
                AppendSeg(bits, guard, useEven ? EanGFixed[core6[i] - '0'] : EanL[core6[i] - '0'], false);
            }
            AppendSeg(bits, guard, "010101", true);

            return new BarcodeResult {
                Format = "UPCE", Bits = bits.ToString(), NormalizedText = full,
                HumanText = ns + "  " + core6 + "  " + chk,
                GuardMask = guard.ToArray(), QuietLeft = 9, QuietRight = 7, BearerBox = false
            };
        }
        else if (format == "ITF14") {
            string digits = ExtractDigits(input);
            if (digits.Length < 13 || digits.Length > 14)
                throw new InvalidOperationException("Το ITF-14 (χαρτοκιβώτια) θέλει 13 ψηφία (υπολογίζει το 14ο) ή 14 ψηφία. Π.χ. 1520123456789");
            int chk = CalcGs1Check(digits.Substring(0, 13));
            if (digits.Length == 14 && (digits[13] - '0') != chk)
                throw new InvalidOperationException("Λάθος 14ο ψηφίο ITF-14! Το σωστό είναι: " + chk);
            string full = digits.Substring(0, 13) + chk;

            StringBuilder bits = new StringBuilder(140);
            bits.Append("1010"); // Start
            for (int i = 0; i < 14; i += 2) {
                string p1 = ItfDigits[full[i] - '0'];
                string p2 = ItfDigits[full[i + 1] - '0'];
                for (int k = 0; k < 5; k++) {
                    bits.Append(p1[k] == 'W' ? "111" : "1");
                    bits.Append(p2[k] == 'W' ? "000" : "0");
                }
            }
            bits.Append("11101"); // Stop
            string hText = full[0] + " " + full.Substring(1,2) + " " + full.Substring(3,5) + " " + full.Substring(8,5) + " " + full[13];
            return new BarcodeResult {
                Format = "ITF14", Bits = bits.ToString(), NormalizedText = full, HumanText = hText,
                GuardMask = new bool[bits.Length], QuietLeft = 10, QuietRight = 10, BearerBox = true
            };
        }
        else if (format == "CODE39") {
            string up = input.ToUpperInvariant().Trim('*');
            if (up.Length == 0) throw new InvalidOperationException("Γράψε κωδικό Code 39 (A-Z, 0-9, -, ., $, /, +, %). Π.χ. NG-2026");
            foreach (char ch in up)
                if (!Code39Map.ContainsKey(ch) || ch == '*')
                    throw new InvalidOperationException("Μη επιτρεπτός χαρακτήρας για Code 39: '" + ch + "'. Δέχεται A-Z, 0-9, - . $ / + % και κενό.");

            string wrapped = "*" + up + "*";
            StringBuilder bits = new StringBuilder();
            for (int c = 0; c < wrapped.Length; c++) {
                string pat = Code39Map[wrapped[c]];
                for (int i = 0; i < 9; i++) {
                    bool isBar = (i % 2 == 0);
                    int w = (pat[i] == 'w') ? 3 : 1;
                    bits.Append(isBar ? '1' : '0', w);
                }
                if (c < wrapped.Length - 1) bits.Append('0'); // inter-char narrow space
            }
            return new BarcodeResult {
                Format = "CODE39", Bits = bits.ToString(), NormalizedText = up, HumanText = "*" + up + "*",
                GuardMask = new bool[bits.Length], QuietLeft = 10, QuietRight = 10, BearerBox = false
            };
        }
        else if (format == "GS1128") {
            // GS1-128 (ISO/IEC 15417): Start C/B + FNC1(102) + optimal C/B AI encoding + FNC1 separators for variable-length AIs
            if (input.Length == 0)
                throw new InvalidOperationException("Γράψε GS1-128 με παρενθέσεις, π.χ. (01)05206000003217(10)B2604(17)281231");
            MatchCollection mc = Regex.Matches(input, @"\((\d{2,4})\)([^\(]+)");
            if (mc.Count == 0)
                throw new InvalidOperationException("Το GS1-128 θέλει Application Identifiers σε παρενθέσεις, π.χ. (01)05206000003217(10)B2604");

            List<int> syms = new List<int>();
            StringBuilder human = new StringBuilder();
            StringBuilder norm = new StringBuilder();
            // Build token stream: each token is either a string segment or "\x1D" (FNC1 separator)
            List<string> tokens = new List<string>();
            HashSet<string> fixedAis = new HashSet<string> { "00","01","02","03","04","11","12","13","14","15","16","17","18","19","20","41" };

            for (int mIdx = 0; mIdx < mc.Count; mIdx++) {
                string ai = mc[mIdx].Groups[1].Value;
                string val = mc[mIdx].Groups[2].Value.Trim();
                if (ai == "01" || ai == "02") {
                    string d = ExtractDigits(val);
                    if (d.Length == 13) d = d + CalcGs1Check(d);
                    if (d.Length != 14) throw new InvalidOperationException("Το (01)/(02) GTIN θέλει 13 ή 14 ψηφία (π.χ. (01)05206000003217).");
                    int chk = CalcGs1Check(d.Substring(0, 13));
                    if ((d[13] - '0') != chk) throw new InvalidOperationException("Λάθος 14ο ψηφίο GTIN στο (" + ai + ")! Σωστό: " + chk);
                    val = d;
                }
                if (mIdx > 0) human.Append(' ');
                human.Append('(').Append(ai).Append(')').Append(val);
                norm.Append('(').Append(ai).Append(')').Append(val);
                tokens.Add(ai + val);

                bool isFixed = fixedAis.Contains(ai) || (ai.Length == 4 && (ai.StartsWith("31") || ai.StartsWith("32") || ai.StartsWith("33") || ai.StartsWith("34") || ai.StartsWith("35") || ai.StartsWith("36"))) || (ai.Length == 3 && ai.StartsWith("41"));
                if (!isFixed && mIdx < mc.Count - 1) tokens.Add("\x1D");
            }

            // Encode token stream into Code 128 C/B with leading FNC1 (102)
            string flat = string.Concat(tokens);
            bool inC = (flat.Length >= 2 && char.IsDigit(flat[0]) && char.IsDigit(flat[1]));
            syms.Add(inC ? 105 : 104); // Start C or Start B
            syms.Add(102);             // Mandatory leading GS1 FNC1

            int pos = 0;
            while (pos < flat.Length) {
                if (flat[pos] == '\x1D') { syms.Add(102); pos++; continue; }
                int dRun = 0;
                while (pos + dRun < flat.Length && char.IsDigit(flat[pos + dRun])) dRun++;

                if (inC) {
                    if (dRun >= 2) {
                        syms.Add(int.Parse(flat.Substring(pos, 2)));
                        pos += 2;
                    } else {
                        syms.Add(100); // Switch to Code B
                        inC = false;
                    }
                } else {
                    if (dRun >= 4 && (dRun % 2 == 0 || dRun >= 6)) {
                        syms.Add(99); // Switch to Code C
                        inC = true;
                    } else {
                        int code = (int)flat[pos] - 32;
                        if (code < 0 || code > 94)
                            throw new InvalidOperationException("Μη επιτρεπτός χαρακτήρας στο GS1-128: '" + flat[pos] + "' (δέχεται λατινικά & αριθμούς).");
                        syms.Add(code);
                        pos++;
                    }
                }
            }

            int checksum = syms[0];
            for (int k = 1; k < syms.Count; k++) checksum += syms[k] * k;
            syms.Add(checksum % 103);
            syms.Add(106); // Stop

            StringBuilder bits = new StringBuilder(syms.Count * 11 + 2);
            foreach (int sym in syms) bits.Append(Code128Patterns[sym]);
            return new BarcodeResult {
                Format = "GS1-128", Bits = bits.ToString(), NormalizedText = norm.ToString(), HumanText = human.ToString(),
                GuardMask = new bool[bits.Length], QuietLeft = 10, QuietRight = 10, BearerBox = false
            };
        }
        else { // CODE128 (Auto B / C — uses high-density Code 128C when pure even digits >= 4!)
            if (input.Length == 0) throw new InvalidOperationException("Γράψε κωδικό SKU/προϊόντος για Code 128 (π.χ. NG-2026-001 ή 52012345678900).");
            bool pureDigits = true;
            foreach (char ch in input) if (ch < '0' || ch > '9') { pureDigits = false; break; }

            StringBuilder bits = new StringBuilder();
            int checksum;
            string subType;
            if (pureDigits && input.Length >= 4 && input.Length % 2 == 0) {
                // Code 128C (2 digits per symbol — super compact!)
                subType = "CODE128C";
                checksum = 105;
                bits.Append(Code128Patterns[105]);
                for (int i = 0; i < input.Length; i += 2) {
                    int val = int.Parse(input.Substring(i, 2));
                    bits.Append(Code128Patterns[val]);
                    checksum += val * ((i / 2) + 1);
                }
            } else {
                subType = "CODE128B";
                checksum = 104;
                bits.Append(Code128Patterns[104]);
                for (int i = 0; i < input.Length; i++) {
                    int code = (int)input[i] - 32;
                    if (code < 0 || code > 94)
                        throw new InvalidOperationException("Το Code 128 δέχεται λατινικούς χαρακτήρες, αριθμούς & σύμβολα (ASCII 32-126).");
                    bits.Append(Code128Patterns[code]);
                    checksum += code * (i + 1);
                }
            }
            bits.Append(Code128Patterns[checksum % 103]);
            bits.Append(Code128Patterns[106]);
            return new BarcodeResult {
                Format = subType, Bits = bits.ToString(), NormalizedText = input, HumanText = input,
                GuardMask = new bool[bits.Length], QuietLeft = 10, QuietRight = 10, BearerBox = false
            };
        }
    }

    private static string ExtractDigits(string s) {
        StringBuilder sb = new StringBuilder();
        foreach (char c in s) if (c >= '0' && c <= '9') sb.Append(c);
        return sb.ToString();
    }

    // Universal GS1 Mod-10 check digit (works for EAN-13 [12], EAN-8 [7], UPC-A [11], ITF-14 [13]!)
    private static int CalcGs1Check(string digits) {
        int sum = 0;
        int len = digits.Length;
        for (int i = 0; i < len; i++) {
            int posFromRight = len - i; // 1 = rightmost data digit (weight 3)
            int w = (posFromRight % 2 == 1) ? 3 : 1;
            sum += (digits[i] - '0') * w;
        }
        return (10 - (sum % 10)) % 10;
    }

    private static char CalcIssnCheckChar(string d7) {
        int sum = 0;
        for (int i = 0; i < 7; i++) sum += (d7[i] - '0') * (8 - i);
        int rem = sum % 11;
        if (rem == 0) return '0';
        int chk = 11 - rem;
        return (chk == 10) ? 'X' : (char)('0' + chk);
    }

    private static string ExpandUpcETo11(char ns, string c) {
        char d5 = c[5];
        if (d5 == '0' || d5 == '1' || d5 == '2') return "" + ns + c[0] + c[1] + d5 + "0000" + c[2] + c[3] + c[4];
        if (d5 == '3') return "" + ns + c[0] + c[1] + c[2] + "00000" + c[3] + c[4];
        if (d5 == '4') return "" + ns + c[0] + c[1] + c[2] + c[3] + "00000" + c[4];
        return "" + ns + c[0] + c[1] + c[2] + c[3] + c[4] + "0000" + d5;
    }

    private static void AppendSeg(StringBuilder sb, List<bool> guard, string seg, bool isGuard) {
        sb.Append(seg);
        for (int i = 0; i < seg.Length; i++) guard.Add(isGuard);
    }

    private sealed class DigitSlot {
        public char Glyph;
        public float CenterMod;   // In modules relative to bar start x0
        public float HeightScale; // 1.0 normal, 0.78 for UPC-A outer digits
        public DigitSlot(char g, float cx, float hs) { Glyph = g; CenterMod = cx; HeightScale = hs; }
    }

    public class BarcodeRenderOptions {
        public string Style = "CLASSIC";      // CLASSIC, PACKAGING_BATCH, PACKAGING_BOX, FLAT
        public string BatchLabel = "Batch No:";
        public int ScalePercent = 100;        // GS1 magnification: 80, 100, 120, 150, 200
        public string HeightMode = "STANDARD";// COMPACT, STANDARD, TALL
        public double BwrMm = 0.0;            // Bar Width Reduction in mm (0, 0.02, 0.04)
        public bool TransparentBg = false;    // Outside corners of rounded box are always transparent
    }

    private static string _cachedOcrFont = null;
    private static string _cachedLabelFont = null;
    private static string PickOcrBFontName() {
        if (_cachedOcrFont != null) return _cachedOcrFont;
        string[] prefs = { "OCR-B 10 BT", "OCR-B", "OCRB", "OCR B", "CFOCR-B", "Cf OcrB", "Consolas", "Cascadia Mono", "Courier New" };
        try {
            using (System.Drawing.Text.InstalledFontCollection ifc = new System.Drawing.Text.InstalledFontCollection()) {
                HashSet<string> avail = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (FontFamily ff in ifc.Families) avail.Add(ff.Name);
                foreach (string p in prefs) {
                    if (avail.Contains(p)) { _cachedOcrFont = p; return _cachedOcrFont; }
                }
            }
        } catch {}
        _cachedOcrFont = "Consolas";
        return _cachedOcrFont;
    }

    private static string PickLabelBoldFontName() {
        if (_cachedLabelFont != null) return _cachedLabelFont;
        string[] prefs = { "Montserrat", "Segoe UI", "Roboto", "Arial" };
        try {
            using (System.Drawing.Text.InstalledFontCollection ifc = new System.Drawing.Text.InstalledFontCollection()) {
                HashSet<string> avail = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (FontFamily ff in ifc.Families) avail.Add(ff.Name);
                foreach (string p in prefs) {
                    if (avail.Contains(p)) { _cachedLabelFont = p; return _cachedLabelFont; }
                }
            }
        } catch {}
        _cachedLabelFont = "Arial";
        return _cachedLabelFont;
    }

    private static List<DigitSlot> BuildGs1DigitSlots(BarcodeResult bc, bool flatStyle) {
        List<DigitSlot> slots = new List<DigitSlot>();
        string d = bc.NormalizedText ?? "";
        string fmt = (bc.Format ?? "").ToUpperInvariant();

        if ((fmt == "EAN13" || fmt == "ISBN13" || fmt == "ISSN") && d.Length == 13) {
            // GS1 / ISO-15420 EAN-13 exact per-digit geometry (95 modules, QuietLeft=11, QuietRight=7)
            slots.Add(new DigitSlot(d[0], flatStyle ? -6.2f : -5.3f, 1.0f));
            float leftStart = flatStyle ? 3.5f : 3.8f, leftSpan = flatStyle ? 41.0f : 40.4f; // inside [3..45]
            for (int k = 0; k < 6; k++)
                slots.Add(new DigitSlot(d[1 + k], leftStart + (k + 0.5f) * (leftSpan / 6f), 1.0f));
            float rightStart = flatStyle ? 50.5f : 50.8f, rightSpan = flatStyle ? 41.0f : 40.4f; // inside [50..92]
            for (int k = 0; k < 6; k++)
                slots.Add(new DigitSlot(d[7 + k], rightStart + (k + 0.5f) * (rightSpan / 6f), 1.0f));
        }
        else if (fmt == "EAN8" && d.Length == 8) {
            // GS1 EAN-8 (67 modules: left 4 in [3..31], right 4 in [36..64])
            float leftStart = 3.6f, leftSpan = 26.8f;
            for (int k = 0; k < 4; k++)
                slots.Add(new DigitSlot(d[k], leftStart + (k + 0.5f) * (leftSpan / 4f), 1.0f));
            float rightStart = 36.6f, rightSpan = 26.8f;
            for (int k = 0; k < 4; k++)
                slots.Add(new DigitSlot(d[4 + k], rightStart + (k + 0.5f) * (rightSpan / 4f), 1.0f));
        }
        else if (fmt == "UPCA" && d.Length == 12) {
            // GS1 UPC-A (95 modules: outer system & check digits at 78% height)
            slots.Add(new DigitSlot(d[0], -4.7f, 0.78f));
            float leftStart = 10.6f, leftSpan = 33.8f;
            for (int k = 0; k < 5; k++)
                slots.Add(new DigitSlot(d[1 + k], leftStart + (k + 0.5f) * (leftSpan / 5f), 1.0f));
            float rightStart = 50.6f, rightSpan = 33.8f;
            for (int k = 0; k < 5; k++)
                slots.Add(new DigitSlot(d[6 + k], rightStart + (k + 0.5f) * (rightSpan / 5f), 1.0f));
            slots.Add(new DigitSlot(d[11], 95f + 4.7f, 0.78f));
        }
        else if (fmt == "UPCE" && d.Length == 8) {
            slots.Add(new DigitSlot(d[0], -4.5f, 0.78f));
            float midStart = 3.6f, midSpan = 40.8f;
            for (int k = 0; k < 6; k++)
                slots.Add(new DigitSlot(d[1 + k], midStart + (k + 0.5f) * (midSpan / 6f), 1.0f));
            slots.Add(new DigitSlot(d[7], 51f + 4.5f, 0.78f));
        }
        return slots;
    }

    private static GraphicsPath BuildPositionedDigitPath(char glyph, string fontName, float centerX, float baselineY, float targetCapH, bool forceRegular) {
        GraphicsPath gp = new GraphicsPath(FillMode.Winding);
        const float refEm = 100f;
        FontStyle st = (forceRegular || fontName.IndexOf("OCR", StringComparison.OrdinalIgnoreCase) >= 0) ? FontStyle.Regular : FontStyle.Bold;
        using (FontFamily ff = new FontFamily(fontName))
        using (StringFormat sf = StringFormat.GenericTypographic) {
            // Reference '0' establishes uniform GS1 cap-height & baseline across all digits 0-9
            RectangleF refB;
            using (GraphicsPath refGp = new GraphicsPath()) {
                refGp.AddString("0", ff, (int)st, refEm, new PointF(0f, 0f), sf);
                refB = refGp.GetBounds();
            }
            gp.AddString(glyph.ToString(), ff, (int)st, refEm, new PointF(0f, 0f), sf);
            RectangleF gb = gp.GetBounds();
            if (refB.Height <= 0.01f || gb.Height <= 0.01f) return gp;

            float k = targetCapH / refB.Height;
            float gxCenter = gb.X + gb.Width * 0.5f;
            float gyBottom = refB.Y + refB.Height; // Shared baseline for all digits

            using (Matrix m = new Matrix()) {
                m.Translate(centerX - gxCenter * k, baselineY - gyBottom * k);
                m.Scale(k, k);
                gp.Transform(m);
            }
        }
        return gp;
    }

    private static GraphicsPath BuildOutlinedTextPath(string text, string fontName, FontStyle style, float anchorX, float baselineY, float targetCapH, bool centerAlign, float maxWidth) {
        GraphicsPath gp = new GraphicsPath(FillMode.Winding);
        if (string.IsNullOrWhiteSpace(text)) return gp;
        const float refEm = 100f;
        using (FontFamily ff = new FontFamily(fontName))
        using (StringFormat sf = StringFormat.GenericTypographic) {
            RectangleF refB;
            using (GraphicsPath refGp = new GraphicsPath()) {
                refGp.AddString("H", ff, (int)style, refEm, new PointF(0f, 0f), sf);
                refB = refGp.GetBounds();
            }
            gp.AddString(text, ff, (int)style, refEm, new PointF(0f, 0f), sf);
            RectangleF gb = gp.GetBounds();
            if (refB.Height <= 0.01f || gb.Width <= 0.01f) return gp;

            float k = targetCapH / refB.Height;
            float kx = k;
            if (maxWidth > 1f && gb.Width * k > maxWidth) {
                float shrink = maxWidth / (gb.Width * k);
                kx = k * shrink;
                k = k * Math.Max(0.72f, shrink);
            }
            float gyBase = refB.Y + refB.Height;
            float tx = centerAlign ? (anchorX - (gb.X + gb.Width * 0.5f) * kx) : (anchorX - gb.X * kx);

            using (Matrix m = new Matrix()) {
                m.Translate(tx, baselineY - gyBase * k);
                m.Scale(kx, k);
                gp.Transform(m);
            }
        }
        return gp;
    }

    private static GraphicsPath CreateRoundedRectPath(float x, float y, float w, float h, float r) {
        GraphicsPath path = new GraphicsPath();
        float maxR = Math.Min(w, h) * 0.5f;
        if (r > maxR) r = maxR;
        float d = r * 2f;
        path.AddArc(x, y, d, d, 180f, 90f);
        path.AddArc(x + w - d, y, d, d, 270f, 90f);
        path.AddArc(x + w - d, y + h - d, d, d, 0f, 90f);
        path.AddArc(x, y + h - d, d, d, 90f, 90f);
        path.CloseFigure();
        return path;
    }

    private static string GraphicsPathToSvgD(GraphicsPath gp) {
        if (gp == null || gp.PointCount == 0) return "";
        PointF[] pts = gp.PathPoints;
        byte[] types = gp.PathTypes;
        StringBuilder d = new StringBuilder(pts.Length * 14);
        int i = 0;
        while (i < pts.Length) {
            byte t = (byte)(types[i] & 0x07);
            bool close = (types[i] & 0x80) != 0;
            if (t == 0) {
                d.AppendFormat(CultureInfo.InvariantCulture, "M{0:0.##} {1:0.##}", pts[i].X, pts[i].Y);
                if (close) d.Append('Z');
                i++;
            } else if (t == 1) {
                d.AppendFormat(CultureInfo.InvariantCulture, "L{0:0.##} {1:0.##}", pts[i].X, pts[i].Y);
                if (close) d.Append('Z');
                i++;
            } else if (t == 3 && i + 2 < pts.Length) {
                bool closeEnd = (types[i + 2] & 0x80) != 0;
                d.AppendFormat(CultureInfo.InvariantCulture, "C{0:0.##} {1:0.##} {2:0.##} {3:0.##} {4:0.##} {5:0.##}",
                    pts[i].X, pts[i].Y, pts[i + 1].X, pts[i + 1].Y, pts[i + 2].X, pts[i + 2].Y);
                if (closeEnd) d.Append('Z');
                i += 3;
            } else {
                i++;
            }
        }
        return d.ToString();
    }

    private sealed class BarcodeLayout {
        public string Style;
        public bool IsPackaging;
        public bool HasBatchStrip;
        public bool FlatBars;
        public bool IsGs1;
        public List<DigitSlot> Gs1Slots;
        public float Unit;
        public float OuterPad;
        public float CardX, CardY, CardW, CardH, CornerR, BorderStroke;
        public float Bearer;
        public float TopHeaderH;
        public float BarX0, BarY0, BarH, GuardExtra;
        public float DigitCapH, DigitBaselineY;
        public float DividerY, BatchStripH, BatchTextX, BatchBaselineY, BatchCapH, BatchMaxW;
        public float CapH, CapY;
        public float TotalW, TotalH;
        public double PhysWmm, PhysHmm;
        public float BwrUnit;
    }

    private static BarcodeLayout ComputeBarcodeLayout(BarcodeResult bc, float unit, BarcodeRenderOptions opt, string caption) {
        if (opt == null) opt = new BarcodeRenderOptions();
        string style = (opt.Style ?? "CLASSIC").ToUpperInvariant();
        bool isPackaging = (style == "PACKAGING_BATCH" || style == "PACKAGING_BOX");
        bool hasBatchStrip = (style == "PACKAGING_BATCH");
        bool flatBars = isPackaging || (style == "FLAT");

        List<DigitSlot> gs1Slots = BuildGs1DigitSlots(bc, flatBars);
        bool isGs1 = gs1Slots.Count > 0;

        int scalePct = opt.ScalePercent < 50 ? 100 : (opt.ScalePercent > 300 ? 200 : opt.ScalePercent);
        double mmPerMod = 0.330 * (scalePct / 100.0);
        double bwrMod = (opt.BwrMm > 0 && mmPerMod > 0) ? Math.Min(0.35, opt.BwrMm / mmPerMod) : 0.0;

        string hMode = (opt.HeightMode ?? "STANDARD").ToUpperInvariant();
        float barHMod;
        if (hMode == "COMPACT") barHMod = isGs1 ? 28.0f : 27.0f;
        else if (hMode == "TALL") barHMod = isGs1 ? 58.0f : 54.0f;
        else barHMod = isGs1 ? 47.0f : 44.0f;

        BarcodeLayout lo = new BarcodeLayout();
        lo.Style = style;
        lo.IsPackaging = isPackaging;
        lo.HasBatchStrip = hasBatchStrip;
        lo.FlatBars = flatBars;
        lo.IsGs1 = isGs1;
        lo.Gs1Slots = gs1Slots;
        lo.Unit = unit;
        lo.BwrUnit = (float)(bwrMod * unit);

        bool hasTop = !string.IsNullOrWhiteSpace(bc.TopHeader);
        bool hasCap = !string.IsNullOrWhiteSpace(caption);

        if (isPackaging) {
            lo.Bearer = 0f;
            lo.OuterPad = 1.6f * unit;
            lo.BorderStroke = 1.45f * unit;
            lo.CornerR = 11.5f * unit;
            float padLeftMod = isGs1 ? 5.5f : 6.0f;
            float padRightMod = isGs1 ? 7.0f : 6.0f;
            float innerWMod = padLeftMod + bc.QuietLeft + bc.Bits.Length + bc.QuietRight + padRightMod;

            lo.CardX = lo.OuterPad;
            lo.CardY = lo.OuterPad;
            lo.CardW = innerWMod * unit;
            lo.TopHeaderH = hasTop ? 8.5f * unit : 0f;

            float topInnerPad = 5.8f * unit + lo.TopHeaderH;
            lo.BarX0 = lo.CardX + (padLeftMod + bc.QuietLeft) * unit;
            lo.BarY0 = lo.CardY + topInnerPad;
            lo.BarH = barHMod * unit;
            lo.GuardExtra = 0f;

            lo.DigitCapH = (isGs1 ? 8.2f : 7.0f) * unit;
            lo.DigitBaselineY = lo.BarY0 + lo.BarH + 2.8f * unit + lo.DigitCapH;

            if (hasBatchStrip) {
                lo.DividerY = lo.DigitBaselineY + 3.4f * unit;
                lo.BatchStripH = 13.6f * unit;
                lo.CardH = (lo.DividerY - lo.CardY) + lo.BatchStripH;
                lo.BatchCapH = 6.8f * unit;
                lo.BatchTextX = lo.CardX + 11.5f * unit;
                lo.BatchBaselineY = lo.DividerY + (lo.BatchStripH * 0.5f) + (lo.BatchCapH * 0.36f);
                lo.BatchMaxW = lo.CardW - 22.0f * unit;
            } else {
                lo.DividerY = 0f;
                lo.BatchStripH = 0f;
                lo.CardH = (lo.DigitBaselineY - lo.CardY) + 5.8f * unit;
            }

            lo.CapH = hasCap ? 8.8f * unit : 0f;
            lo.TotalW = lo.CardW + lo.OuterPad * 2f;
            lo.TotalH = (float)Math.Ceiling(lo.CardY + lo.CardH + lo.OuterPad + lo.CapH);
            lo.CapY = lo.CardY + lo.CardH + lo.OuterPad + 5.8f * unit;
        } else {
            lo.Bearer = bc.BearerBox ? 3.5f * unit : 0f;
            lo.OuterPad = 0f;
            int totalMods = bc.QuietLeft + bc.Bits.Length + bc.QuietRight;
            lo.TotalW = totalMods * unit + lo.Bearer * 2f;
            lo.TopHeaderH = hasTop ? 10.0f * unit : 0f;
            lo.BarX0 = lo.Bearer + bc.QuietLeft * unit;
            lo.BarY0 = 3.5f * unit + lo.TopHeaderH + lo.Bearer;
            lo.BarH = barHMod * unit;
            lo.GuardExtra = flatBars ? 0f : (isGs1 ? 8.4f : 6.0f) * unit;
            lo.DigitCapH = (isGs1 ? (flatBars ? 8.0f : 7.6f) : 6.6f) * unit;
            lo.DigitBaselineY = flatBars
                ? (lo.BarY0 + lo.BarH + 2.6f * unit + lo.DigitCapH)
                : (lo.BarY0 + lo.BarH + lo.GuardExtra + (isGs1 ? 0.2f * unit : 2.5f * unit));
            lo.CapH = hasCap ? 9.0f * unit : 0f;
            lo.CapY = lo.DigitBaselineY + lo.Bearer + 7.2f * unit;
            lo.TotalH = (float)Math.Ceiling(lo.DigitBaselineY + (isGs1 ? 1.8f * unit : 4.5f * unit) + lo.Bearer + lo.CapH + 3.5f * unit);
        }

        lo.PhysWmm = (lo.TotalW / unit) * mmPerMod;
        lo.PhysHmm = (lo.TotalH / unit) * mmPerMod;
        return lo;
    }

    public static string GetPhysicalDimsText(BarcodeResult bc, BarcodeRenderOptions opt, string caption) {
        BarcodeLayout lo = ComputeBarcodeLayout(bc, 3.0f, opt, caption);
        return string.Format(CultureInfo.InvariantCulture, "{0:0.0} × {1:0.0} mm", lo.PhysWmm, lo.PhysHmm);
    }

    public static Bitmap RenderBarcodeBitmap(BarcodeResult bc, int scale, Color fg, Color bg, string caption, BarcodeRenderOptions opt) {
        if (scale < 2) scale = 2;
        BarcodeLayout lo = ComputeBarcodeLayout(bc, (float)scale, opt, caption);
        int w = Math.Max(16, (int)Math.Ceiling(lo.TotalW));
        int h = Math.Max(16, (int)Math.Ceiling(lo.TotalH));
        string ocrFont = PickOcrBFontName();
        string lblFont = PickLabelBoldFontName();

        Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        bmp.SetResolution(300f, 300f);
        using (Graphics g = Graphics.FromImage(bmp)) {
            if (lo.IsPackaging || (opt != null && opt.TransparentBg)) {
                g.Clear(Color.Transparent);
            } else {
                g.Clear(bg);
            }

            using (SolidBrush fgBrush = new SolidBrush(fg))
            using (SolidBrush bgBrush = new SolidBrush(bg)) {
                if (lo.IsPackaging) {
                    g.SmoothingMode = SmoothingMode.HighQuality;
                    float halfS = lo.BorderStroke * 0.5f;
                    using (GraphicsPath cardPath = CreateRoundedRectPath(
                        lo.CardX + halfS, lo.CardY + halfS,
                        lo.CardW - lo.BorderStroke, lo.CardH - lo.BorderStroke,
                        lo.CornerR)) {
                        if (opt == null || !opt.TransparentBg) {
                            g.FillPath(bgBrush, cardPath);
                        }
                        if (lo.HasBatchStrip) {
                            using (Pen divPen = new Pen(fg, lo.BorderStroke)) {
                                g.SetClip(cardPath);
                                g.DrawLine(divPen, lo.CardX, lo.DividerY, lo.CardX + lo.CardW, lo.DividerY);
                                g.ResetClip();
                            }
                        }
                        using (Pen borderPen = new Pen(fg, lo.BorderStroke)) {
                            borderPen.LineJoin = LineJoin.Round;
                            g.DrawPath(borderPen, cardPath);
                        }
                    }
                }

                if (lo.TopHeaderH > 0) {
                    g.SmoothingMode = SmoothingMode.HighQuality;
                    float hdrY = (lo.IsPackaging ? lo.CardY + 4.5f * scale : 2.5f * scale) + 4.8f * scale;
                    using (GraphicsPath hdrGp = BuildOutlinedTextPath(bc.TopHeader, ocrFont, FontStyle.Regular, lo.TotalW * 0.5f, hdrY, 4.8f * scale, true, lo.TotalW * 0.88f))
                        g.FillPath(fgBrush, hdrGp);
                }

                // GS1 ITF-14 Bearer Box (non-packaging mode)
                if (!lo.IsPackaging && bc.BearerBox) {
                    g.SmoothingMode = SmoothingMode.None;
                    float bx = scale * 1.5f, by = lo.BarY0 - lo.Bearer;
                    float bw = lo.TotalW - scale * 3f, bh = lo.BarH + lo.Bearer * 2f;
                    using (Pen bp = new Pen(fg, lo.Bearer)) {
                        g.DrawRectangle(bp, bx + lo.Bearer / 2f, by + lo.Bearer / 2f, bw - lo.Bearer, bh - lo.Bearer);
                    }
                }

                // Draw merged solid bars (zero subpixel seams + optional BWR!)
                g.SmoothingMode = lo.BwrUnit > 0.01f ? SmoothingMode.HighQuality : SmoothingMode.None;
                int i = 0;
                while (i < bc.Bits.Length) {
                    if (bc.Bits[i] != '1') { i++; continue; }
                    bool isG = !lo.FlatBars && bc.GuardMask[i];
                    int start = i;
                    while (i < bc.Bits.Length && bc.Bits[i] == '1' && ((!lo.FlatBars && bc.GuardMask[i]) == isG)) i++;
                    float x = lo.BarX0 + start * scale + lo.BwrUnit * 0.5f;
                    float bw = (i - start) * scale - lo.BwrUnit;
                    if (bw < 0.5f) bw = 0.5f;
                    float bh = isG ? (lo.BarH + lo.GuardExtra) : lo.BarH;
                    g.FillRectangle(fgBrush, x, lo.BarY0, bw, bh);
                }

                // Draw crisp anti-aliased OCR-B digits
                g.SmoothingMode = SmoothingMode.HighQuality;
                if (lo.IsGs1) {
                    for (int s = 0; s < lo.Gs1Slots.Count; s++) {
                        DigitSlot sl = lo.Gs1Slots[s];
                        float cx = lo.BarX0 + sl.CenterMod * scale;
                        float ch = lo.DigitCapH * sl.HeightScale;
                        using (GraphicsPath gp = BuildPositionedDigitPath(sl.Glyph, ocrFont, cx, lo.DigitBaselineY, ch, lo.FlatBars))
                            g.FillPath(fgBrush, gp);
                    }
                } else {
                    float maxTextW = (lo.IsPackaging ? lo.CardW - 14f * scale : lo.TotalW - 8f * scale);
                    using (GraphicsPath gp = BuildOutlinedTextPath(bc.HumanText, ocrFont, FontStyle.Regular, lo.TotalW * 0.5f, lo.DigitBaselineY, lo.DigitCapH, true, maxTextW))
                        g.FillPath(fgBrush, gp);
                }

                // Draw Batch No: label inside bottom strip
                if (lo.HasBatchStrip && opt != null && !string.IsNullOrWhiteSpace(opt.BatchLabel)) {
                    using (GraphicsPath batchGp = BuildOutlinedTextPath(opt.BatchLabel.Trim(), lblFont, FontStyle.Bold, lo.BatchTextX, lo.BatchBaselineY, lo.BatchCapH, false, lo.BatchMaxW))
                        g.FillPath(fgBrush, batchGp);
                }

                if (lo.CapH > 0) {
                    using (GraphicsPath capGp = BuildOutlinedTextPath(caption.Trim(), lblFont, FontStyle.Regular, lo.TotalW * 0.5f, lo.CapY, 4.2f * scale, true, lo.TotalW * 0.92f))
                        g.FillPath(fgBrush, capGp);
                }
            }
        }
        return bmp;
    }

    public static Bitmap RenderBarcodeBitmap(BarcodeResult bc, int scale, Color fg, Color bg, string caption) {
        return RenderBarcodeBitmap(bc, scale, fg, bg, caption, new BarcodeRenderOptions());
    }

    public static string RenderBarcodeSvg(BarcodeResult bc, string fgHex, string bgHex, string caption, BarcodeRenderOptions opt) {
        const float unit = 3.0f; // 1 module = 3 SVG units
        if (opt == null) opt = new BarcodeRenderOptions();
        BarcodeLayout lo = ComputeBarcodeLayout(bc, unit, opt, caption);
        string ocrFont = PickOcrBFontName();
        string lblFont = PickLabelBoldFontName();

        StringBuilder sb = new StringBuilder(16384);
        sb.AppendLine("<?xml version=\"1.0\" encoding=\"UTF-8\"?>");
        sb.AppendFormat(CultureInfo.InvariantCulture,
            "<!-- GS1 / ISO-15420 Print-Ready Vector Barcode ({0} | {1}% Scale | BWR {2:0.00}mm) | Outlined Vector Curves (Zero Font Dependencies) -->\n",
            lo.Style, opt.ScalePercent, opt.BwrMm);
        sb.AppendLine("<!-- Generated by PC Manager & Tools | created by Nilly graphics (Sotiris Christos) | https://nillygraphics.com/ -->");
        sb.AppendFormat(CultureInfo.InvariantCulture,
            "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 {0:0.##} {1:0.##}\" width=\"{2:0.##}mm\" height=\"{3:0.##}mm\" data-format=\"{4}\" data-code=\"{5}\" data-style=\"{6}\">\n",
            lo.TotalW, lo.TotalH, lo.PhysWmm, lo.PhysHmm,
            System.Security.SecurityElement.Escape(bc.Format),
            System.Security.SecurityElement.Escape(bc.NormalizedText),
            System.Security.SecurityElement.Escape(lo.Style));

        if (lo.IsPackaging) {
            float halfS = lo.BorderStroke * 0.5f;
            float rx = lo.CardX + halfS, ry = lo.CardY + halfS;
            float rw = lo.CardW - lo.BorderStroke, rh = lo.CardH - lo.BorderStroke;
            sb.AppendLine("  <defs>");
            sb.AppendFormat(CultureInfo.InvariantCulture,
                "    <clipPath id=\"card-clip\"><rect x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{3:0.##}\" rx=\"{4:0.##}\" ry=\"{4:0.##}\"/></clipPath>\n",
                rx, ry, rw, rh, lo.CornerR);
            sb.AppendLine("  </defs>");
            // Rounded label fill (omitted when TransparentBg = true!)
            if (!opt.TransparentBg) {
                sb.AppendFormat(CultureInfo.InvariantCulture,
                    "  <rect id=\"label-bg\" x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{3:0.##}\" rx=\"{4:0.##}\" ry=\"{4:0.##}\" fill=\"{5}\"/>\n",
                    rx, ry, rw, rh, lo.CornerR, bgHex);
            }
            if (lo.HasBatchStrip) {
                sb.AppendFormat(CultureInfo.InvariantCulture,
                    "  <line id=\"batch-divider\" x1=\"{0:0.##}\" y1=\"{1:0.##}\" x2=\"{2:0.##}\" y2=\"{1:0.##}\" stroke=\"{3}\" stroke-width=\"{4:0.##}\" clip-path=\"url(#card-clip)\"/>\n",
                    lo.CardX, lo.DividerY, lo.CardX + lo.CardW, fgHex, lo.BorderStroke);
            }
            sb.AppendFormat(CultureInfo.InvariantCulture,
                "  <rect id=\"label-border\" x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{3:0.##}\" rx=\"{4:0.##}\" ry=\"{4:0.##}\" fill=\"none\" stroke=\"{5}\" stroke-width=\"{6:0.##}\"/>\n",
                rx, ry, rw, rh, lo.CornerR, fgHex, lo.BorderStroke);
        } else if (!opt.TransparentBg) {
            sb.AppendFormat("  <rect id=\"canvas-bg\" width=\"100%\" height=\"100%\" fill=\"{0}\"/>\n", bgHex);
        }

        if (lo.TopHeaderH > 0) {
            float hdrY = (lo.IsPackaging ? lo.CardY + 4.5f * unit : 2.5f * unit) + 4.8f * unit;
            using (GraphicsPath hdrGp = BuildOutlinedTextPath(bc.TopHeader, ocrFont, FontStyle.Regular, lo.TotalW * 0.5f, hdrY, 4.8f * unit, true, lo.TotalW * 0.88f)) {
                string dAttr = GraphicsPathToSvgD(hdrGp);
                if (!string.IsNullOrEmpty(dAttr))
                    sb.AppendFormat("  <path id=\"top-header-outlined\" fill=\"{0}\" d=\"{1}\"/>\n", fgHex, dAttr);
            }
        }

        if (!lo.IsPackaging && bc.BearerBox) {
            sb.AppendFormat(CultureInfo.InvariantCulture,
                "  <rect id=\"bearer-box\" x=\"{0:0.##}\" y=\"{1:0.##}\" width=\"{2:0.##}\" height=\"{3:0.##}\" fill=\"none\" stroke=\"{4}\" stroke-width=\"{5:0.##}\"/>\n",
                lo.Bearer / 2f + 4f, lo.BarY0 - lo.Bearer / 2f, lo.TotalW - lo.Bearer - 8f, lo.BarH + lo.Bearer, fgHex, lo.Bearer);
        }

        // 1. Merged solid bars (1 clean <rect> per bar — zero anti-alias seams in Illustrator / CorelDRAW / Affinity!)
        sb.AppendFormat("  <g id=\"bars\" fill=\"{0}\" shape-rendering=\"crispEdges\">\n", fgHex);
        int i = 0;
        while (i < bc.Bits.Length) {
            if (bc.Bits[i] != '1') { i++; continue; }
            bool isG = !lo.FlatBars && bc.GuardMask[i];
            int start = i;
            while (i < bc.Bits.Length && bc.Bits[i] == '1' && ((!lo.FlatBars && bc.GuardMask[i]) == isG)) i++;
            float x = lo.BarX0 + start * unit + lo.BwrUnit * 0.5f;
            float bw = (i - start) * unit - lo.BwrUnit;
            if (bw < 0.25f) bw = 0.25f;
            float bh = isG ? (lo.BarH + lo.GuardExtra) : lo.BarH;
            sb.AppendFormat(CultureInfo.InvariantCulture,
                "    <rect x=\"{0:0.###}\" y=\"{1:0.##}\" width=\"{2:0.###}\" height=\"{3:0.##}\"/>\n", x, lo.BarY0, bw, bh);
        }
        sb.AppendLine("  </g>");

        // 2. Outlined vector OCR-B digits (100% font-independent cubic Bezier <path> curves!)
        sb.AppendFormat("  <g id=\"digits-outlined\" fill=\"{0}\">\n", fgHex);
        if (lo.IsGs1) {
            for (int s = 0; s < lo.Gs1Slots.Count; s++) {
                DigitSlot sl = lo.Gs1Slots[s];
                float cx = lo.BarX0 + sl.CenterMod * unit;
                float ch = lo.DigitCapH * sl.HeightScale;
                using (GraphicsPath gp = BuildPositionedDigitPath(sl.Glyph, ocrFont, cx, lo.DigitBaselineY, ch, lo.FlatBars)) {
                    string dAttr = GraphicsPathToSvgD(gp);
                    if (!string.IsNullOrEmpty(dAttr))
                        sb.AppendFormat("    <path d=\"{0}\"/>\n", dAttr);
                }
            }
        } else {
            float maxTextW = (lo.IsPackaging ? lo.CardW - 14f * unit : lo.TotalW - 8f * unit);
            using (GraphicsPath gp = BuildOutlinedTextPath(bc.HumanText, ocrFont, FontStyle.Regular, lo.TotalW * 0.5f, lo.DigitBaselineY, lo.DigitCapH, true, maxTextW)) {
                string dAttr = GraphicsPathToSvgD(gp);
                if (!string.IsNullOrEmpty(dAttr))
                    sb.AppendFormat("    <path d=\"{0}\"/>\n", dAttr);
            }
        }
        sb.AppendLine("  </g>");

        // 3. Outlined Batch No: label (zero missing-font warnings at print shop!)
        if (lo.HasBatchStrip && !string.IsNullOrWhiteSpace(opt.BatchLabel)) {
            using (GraphicsPath batchGp = BuildOutlinedTextPath(opt.BatchLabel.Trim(), lblFont, FontStyle.Bold, lo.BatchTextX, lo.BatchBaselineY, lo.BatchCapH, false, lo.BatchMaxW)) {
                string dAttr = GraphicsPathToSvgD(batchGp);
                if (!string.IsNullOrEmpty(dAttr))
                    sb.AppendFormat("  <path id=\"batch-label-outlined\" fill=\"{0}\" d=\"{1}\"/>\n", fgHex, dAttr);
            }
        }

        if (lo.CapH > 0) {
            using (GraphicsPath capGp = BuildOutlinedTextPath(caption.Trim(), lblFont, FontStyle.Regular, lo.TotalW * 0.5f, lo.CapY, 4.2f * unit, true, lo.TotalW * 0.92f)) {
                string dAttr = GraphicsPathToSvgD(capGp);
                if (!string.IsNullOrEmpty(dAttr))
                    sb.AppendFormat("  <path id=\"caption-outlined\" fill=\"{0}\" d=\"{1}\"/>\n", fgHex, dAttr);
            }
        }
        sb.AppendLine("</svg>");
        return sb.ToString();
    }

    public static string RenderBarcodeSvg(BarcodeResult bc, string fgHex, string bgHex, string caption) {
        return RenderBarcodeSvg(bc, fgHex, bgHex, caption, new BarcodeRenderOptions());
    }

    // =========================================================================
    // 3. PURE NATIVE PRINT-READY VECTOR PDF 1.4 GENERATOR (DeviceCMYK / Pure K100!)
    //    Zero external DLLs | Exact physical mm MediaBox | Outlined vector paths
    // =========================================================================
    private static string HexToPdfCmyk(string hex) {
        Color c = ParseHexColorInternal(hex, Color.Black);
        if (c.R == 0 && c.G == 0 && c.B == 0) return "0 0 0 1";         // Pure Print K100!
        if (c.R == 255 && c.G == 255 && c.B == 255) return "0 0 0 0";   // Pure White Paper
        double r = c.R / 255.0, g = c.G / 255.0, b = c.B / 255.0;
        double k = 1.0 - Math.Max(r, Math.Max(g, b));
        if (k >= 0.999) return "0 0 0 1";
        double cy = (1.0 - r - k) / (1.0 - k);
        double mg = (1.0 - g - k) / (1.0 - k);
        double yl = (1.0 - b - k) / (1.0 - k);
        return string.Format(CultureInfo.InvariantCulture, "{0:0.####} {1:0.####} {2:0.####} {3:0.####}", cy, mg, yl, k);
    }

    private static string GraphicsPathToPdfOps(GraphicsPath gp, double s, double pageHpt) {
        if (gp == null || gp.PointCount == 0) return "";
        PointF[] pts = gp.PathPoints;
        byte[] types = gp.PathTypes;
        StringBuilder sb = new StringBuilder(pts.Length * 18);
        int i = 0;
        while (i < pts.Length) {
            byte t = (byte)(types[i] & 0x07);
            bool close = (types[i] & 0x80) != 0;
            if (t == 0) {
                sb.AppendFormat(CultureInfo.InvariantCulture, "{0:0.###} {1:0.###} m\n", pts[i].X * s, pageHpt - pts[i].Y * s);
                if (close) sb.Append("h\n");
                i++;
            } else if (t == 1) {
                sb.AppendFormat(CultureInfo.InvariantCulture, "{0:0.###} {1:0.###} l\n", pts[i].X * s, pageHpt - pts[i].Y * s);
                if (close) sb.Append("h\n");
                i++;
            } else if (t == 3 && i + 2 < pts.Length) {
                bool closeEnd = (types[i + 2] & 0x80) != 0;
                sb.AppendFormat(CultureInfo.InvariantCulture, "{0:0.###} {1:0.###} {2:0.###} {3:0.###} {4:0.###} {5:0.###} c\n",
                    pts[i].X * s, pageHpt - pts[i].Y * s,
                    pts[i + 1].X * s, pageHpt - pts[i + 1].Y * s,
                    pts[i + 2].X * s, pageHpt - pts[i + 2].Y * s);
                if (closeEnd) sb.Append("h\n");
                i += 3;
            } else {
                i++;
            }
        }
        return sb.ToString();
    }

    private static byte[] BuildSinglePagePdf(double pageWmm, double pageHmm, string contentStream, Bitmap logoBmp, Color logoBgFallback) {
        const double mmToPt = 72.0 / 25.4;
        double wPt = pageWmm * mmToPt;
        double hPt = pageHmm * mmToPt;

        byte[] contentBytes = Encoding.ASCII.GetBytes(contentStream);
        byte[] imgRgbBytes = null;
        int imgW = 0, imgH = 0;
        if (logoBmp != null) {
            imgW = logoBmp.Width; imgH = logoBmp.Height;
            imgRgbBytes = new byte[imgW * imgH * 3];
            int idx = 0;
            for (int y = 0; y < imgH; y++) {
                for (int x = 0; x < imgW; x++) {
                    Color px = logoBmp.GetPixel(x, y);
                    double a = px.A / 255.0;
                    imgRgbBytes[idx++] = (byte)Math.Round(px.R * a + logoBgFallback.R * (1.0 - a));
                    imgRgbBytes[idx++] = (byte)Math.Round(px.G * a + logoBgFallback.G * (1.0 - a));
                    imgRgbBytes[idx++] = (byte)Math.Round(px.B * a + logoBgFallback.B * (1.0 - a));
                }
            }
        }

        using (MemoryStream ms = new MemoryStream(contentBytes.Length + 4096)) {
            Action<string> writeAscii = (s) => { byte[] b = Encoding.ASCII.GetBytes(s); ms.Write(b, 0, b.Length); };
            List<long> offsets = new List<long>();
            offsets.Add(0); // obj 0 free

            writeAscii("%PDF-1.4\n");
            ms.Write(new byte[] { 0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A }, 0, 6);

            // 1: Catalog
            offsets.Add(ms.Position);
            writeAscii("1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n");

            // 2: Pages
            offsets.Add(ms.Position);
            writeAscii("2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n");

            // 3: Page
            offsets.Add(ms.Position);
            string xobjRes = (imgRgbBytes != null) ? " /XObject << /Im1 5 0 R >>" : "";
            writeAscii(string.Format(CultureInfo.InvariantCulture,
                "3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {0:0.###} {1:0.###}] /Resources << /ProcSet [/PDF /ImageC]{2} >> /Contents 4 0 R >>\nendobj\n",
                wPt, hPt, xobjRes));

            // 4: Content Stream
            offsets.Add(ms.Position);
            writeAscii(string.Format(CultureInfo.InvariantCulture, "4 0 obj\n<< /Length {0} >>\nstream\n", contentBytes.Length));
            ms.Write(contentBytes, 0, contentBytes.Length);
            writeAscii("\nendstream\nendobj\n");

            // 5: Optional Image XObject (Logo)
            if (imgRgbBytes != null) {
                offsets.Add(ms.Position);
                writeAscii(string.Format(CultureInfo.InvariantCulture,
                    "5 0 obj\n<< /Type /XObject /Subtype /Image /Width {0} /Height {1} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Length {2} >>\nstream\n",
                    imgW, imgH, imgRgbBytes.Length));
                ms.Write(imgRgbBytes, 0, imgRgbBytes.Length);
                writeAscii("\nendstream\nendobj\n");
            }

            long xrefPos = ms.Position;
            writeAscii(string.Format(CultureInfo.InvariantCulture, "xref\n0 {0}\n0000000000 65535 f \n", offsets.Count));
            for (int k = 1; k < offsets.Count; k++)
                writeAscii(string.Format(CultureInfo.InvariantCulture, "{0:D10} 00000 n \n", offsets[k]));

            writeAscii(string.Format(CultureInfo.InvariantCulture,
                "trailer\n<< /Size {0} /Root 1 0 R >>\nstartxref\n{1}\n%%EOF\n", offsets.Count, xrefPos));
            return ms.ToArray();
        }
    }

    public static byte[] RenderBarcodePdf(BarcodeResult bc, string fgHex, string bgHex, string caption, BarcodeRenderOptions opt) {
        const float unit = 3.0f;
        const double mmToPt = 72.0 / 25.4;
        if (opt == null) opt = new BarcodeRenderOptions();
        BarcodeLayout lo = ComputeBarcodeLayout(bc, unit, opt, caption);
        double wPt = lo.PhysWmm * mmToPt;
        double hPt = lo.PhysHmm * mmToPt;
        double s = wPt / lo.TotalW; // layout units -> PDF points
        string fgCmyk = HexToPdfCmyk(fgHex);
        string bgCmyk = HexToPdfCmyk(bgHex);
        string ocrFont = PickOcrBFontName();
        string lblFont = PickLabelBoldFontName();

        StringBuilder ps = new StringBuilder(16384);
        ps.Append("q\n");

        if (lo.IsPackaging) {
            float halfS = lo.BorderStroke * 0.5f;
            using (GraphicsPath cardP = CreateRoundedRectPath(lo.CardX + halfS, lo.CardY + halfS, lo.CardW - lo.BorderStroke, lo.CardH - lo.BorderStroke, lo.CornerR)) {
                string cardOps = GraphicsPathToPdfOps(cardP, s, hPt);
                if (!opt.TransparentBg) {
                    ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", bgCmyk, cardOps);
                }
                if (lo.HasBatchStrip) {
                    ps.Append("q\n");
                    ps.Append(cardOps);
                    ps.Append("W n\n");
                    ps.AppendFormat(CultureInfo.InvariantCulture, "{0} K\n{1:0.###} w\n{2:0.###} {3:0.###} m {4:0.###} {3:0.###} l S\n",
                        fgCmyk, lo.BorderStroke * s, lo.CardX * s, hPt - lo.DividerY * s, (lo.CardX + lo.CardW) * s);
                    ps.Append("Q\n");
                }
                ps.AppendFormat(CultureInfo.InvariantCulture, "{0} K\n{1:0.###} w 1 j\n{2}S\n", fgCmyk, lo.BorderStroke * s, cardOps);
            }
        } else if (!opt.TransparentBg) {
            ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n0 0 {1:0.###} {2:0.###} re f\n", bgCmyk, wPt, hPt);
        }

        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{0} K\n", fgCmyk);

        if (lo.TopHeaderH > 0) {
            float hdrY = (lo.IsPackaging ? lo.CardY + 4.5f * unit : 2.5f * unit) + 4.8f * unit;
            using (GraphicsPath hdrGp = BuildOutlinedTextPath(bc.TopHeader, ocrFont, FontStyle.Regular, lo.TotalW * 0.5f, hdrY, 4.8f * unit, true, lo.TotalW * 0.88f)) {
                string ops = GraphicsPathToPdfOps(hdrGp, s, hPt);
                if (ops.Length > 0) ps.Append(ops).Append("f\n");
            }
        }

        if (!lo.IsPackaging && bc.BearerBox) {
            double bx = (lo.Bearer / 2f + 4f) * s;
            double bw = (lo.TotalW - lo.Bearer - 8f) * s;
            double bh = (lo.BarH + lo.Bearer) * s;
            double by = hPt - ((lo.BarY0 - lo.Bearer / 2f) * s + bh);
            ps.AppendFormat(CultureInfo.InvariantCulture, "{0:0.###} w\n{1:0.###} {2:0.###} {3:0.###} {4:0.###} re S\n", lo.Bearer * s, bx, by, bw, bh);
        }

        // Solid Vector Bars (Pure K100 CMYK!)
        int i = 0;
        while (i < bc.Bits.Length) {
            if (bc.Bits[i] != '1') { i++; continue; }
            bool isG = !lo.FlatBars && bc.GuardMask[i];
            int start = i;
            while (i < bc.Bits.Length && bc.Bits[i] == '1' && ((!lo.FlatBars && bc.GuardMask[i]) == isG)) i++;
            double rx = (lo.BarX0 + start * unit + lo.BwrUnit * 0.5f) * s;
            double rw = Math.Max(0.25f, (i - start) * unit - lo.BwrUnit) * s;
            double rh = (isG ? (lo.BarH + lo.GuardExtra) : lo.BarH) * s;
            double ry = hPt - (lo.BarY0 * s + rh);
            ps.AppendFormat(CultureInfo.InvariantCulture, "{0:0.###} {1:0.###} {2:0.###} {3:0.###} re f\n", rx, ry, rw, rh);
        }

        // Outlined OCR-B digits
        if (lo.IsGs1) {
            for (int k = 0; k < lo.Gs1Slots.Count; k++) {
                DigitSlot sl = lo.Gs1Slots[k];
                using (GraphicsPath gp = BuildPositionedDigitPath(sl.Glyph, ocrFont, lo.BarX0 + sl.CenterMod * unit, lo.DigitBaselineY, lo.DigitCapH * sl.HeightScale, lo.FlatBars)) {
                    string ops = GraphicsPathToPdfOps(gp, s, hPt);
                    if (ops.Length > 0) ps.Append(ops).Append("f\n");
                }
            }
        } else {
            float maxTextW = (lo.IsPackaging ? lo.CardW - 14f * unit : lo.TotalW - 8f * unit);
            using (GraphicsPath gp = BuildOutlinedTextPath(bc.HumanText, ocrFont, FontStyle.Regular, lo.TotalW * 0.5f, lo.DigitBaselineY, lo.DigitCapH, true, maxTextW)) {
                string ops = GraphicsPathToPdfOps(gp, s, hPt);
                if (ops.Length > 0) ps.Append(ops).Append("f\n");
            }
        }

        if (lo.HasBatchStrip && !string.IsNullOrWhiteSpace(opt.BatchLabel)) {
            using (GraphicsPath batchGp = BuildOutlinedTextPath(opt.BatchLabel.Trim(), lblFont, FontStyle.Bold, lo.BatchTextX, lo.BatchBaselineY, lo.BatchCapH, false, lo.BatchMaxW)) {
                string ops = GraphicsPathToPdfOps(batchGp, s, hPt);
                if (ops.Length > 0) ps.Append(ops).Append("f\n");
            }
        }

        if (lo.CapH > 0) {
            using (GraphicsPath capGp = BuildOutlinedTextPath(caption.Trim(), lblFont, FontStyle.Regular, lo.TotalW * 0.5f, lo.CapY, 4.2f * unit, true, lo.TotalW * 0.92f)) {
                string ops = GraphicsPathToPdfOps(capGp, s, hPt);
                if (ops.Length > 0) ps.Append(ops).Append("f\n");
            }
        }

        ps.Append("Q\n");
        return BuildSinglePagePdf(lo.PhysWmm, lo.PhysHmm, ps.ToString(), null, Color.White);
    }

    public static byte[] RenderQrPdf(QrResult qr, string fgHex, string bgHex, QrRenderOptions opt, string caption) {
        const double mmToPt = 72.0 / 25.4;
        if (opt == null) opt = new QrRenderOptions { Style = "CLASSIC" };
        QrCardLayout lo = ComputeQrLayout(qr, 500f, opt, caption);
        bool isCard = (lo.Style == "SIDE_CARD" || lo.Style == "BOTTOM_CARD");
        double wPt = lo.PhysWmm * mmToPt;
        double hPt = lo.PhysHmm * mmToPt;
        double s = wPt / lo.TotalW;
        string fgCmyk = HexToPdfCmyk(fgHex);
        string bgCmyk = HexToPdfCmyk(bgHex);
        string accHex = string.IsNullOrWhiteSpace(opt.AccentHex) ? fgHex : opt.AccentHex.Trim();
        string accCmyk = HexToPdfCmyk(accHex);
        string txtCmyk = IsColorDark(ParseHexColorInternal(accHex, Color.Black)) ? "0 0 0 0" : "0 0 0 1";
        string lblFont = PickLabelBoldFontName();
        Bitmap logoBmp = LoadLogoBitmapSafe(opt.LogoPath);
        Color bgCol = ParseHexColorInternal(bgHex, Color.White);

        StringBuilder ps = new StringBuilder(32768);
        try {
            ps.Append("q\n");
            if (lo.Style == "SIDE_CARD") {
                using (GraphicsPath leftP = CreatePartialRoundedRectPath(lo.LeftX, lo.LeftY, lo.LeftW, lo.LeftH, lo.OuterR, 0f, 0f, lo.OuterR))
                using (GraphicsPath innerP = CreatePartialRoundedRectPath(lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerSize, lo.InnerR, lo.InnerR, lo.InnerR, lo.InnerR)) {
                    if (opt.TransparentBg) {
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}{2}f*\n", fgCmyk, GraphicsPathToPdfOps(leftP, s, hPt), GraphicsPathToPdfOps(innerP, s, hPt));
                    } else {
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", fgCmyk, GraphicsPathToPdfOps(leftP, s, hPt));
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", bgCmyk, GraphicsPathToPdfOps(innerP, s, hPt));
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1:0.###} 0 {2:0.###} {3:0.###} re f\n", bgCmyk, lo.LeftW * s, lo.GapW * s, hPt);
                    }
                }
                using (GraphicsPath tabP = CreatePartialRoundedRectPath(lo.TabX, lo.TabY, lo.TabW, lo.TabH, 0f, lo.OuterR, lo.OuterR, 0f))
                    ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", accCmyk, GraphicsPathToPdfOps(tabP, s, hPt));

                string l1 = (opt.LabelLine1 ?? "").Trim(), l2 = (opt.LabelLine2 ?? "").Trim();
                bool has1 = l1.Length > 0, has2 = l2.Length > 0;
                float tabMidX = lo.TabX + lo.TabW * 0.5f, tabMidY = lo.TabY + lo.TabH * 0.5f;
                float maxSpan = lo.TabH - lo.OuterR * 1.45f;
                ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n", txtCmyk);
                if (has1 && has2) {
                    using (GraphicsPath p1 = BuildRotatedTextPath(l1, lblFont, FontStyle.Bold, tabMidX - lo.TabW * 0.175f, tabMidY, lo.TabW * 0.215f, maxSpan, -90f))
                        ps.Append(GraphicsPathToPdfOps(p1, s, hPt)).Append("f\n");
                    using (GraphicsPath p2 = BuildRotatedTextPath(l2, lblFont, FontStyle.Regular, tabMidX + lo.TabW * 0.185f, tabMidY, lo.TabW * 0.165f, maxSpan, -90f))
                        ps.Append(GraphicsPathToPdfOps(p2, s, hPt)).Append("f\n");
                } else if (has1 || has2) {
                    using (GraphicsPath p1 = BuildRotatedTextPath(has1 ? l1 : l2, lblFont, FontStyle.Bold, tabMidX, tabMidY, lo.TabW * 0.25f, maxSpan, -90f))
                        ps.Append(GraphicsPathToPdfOps(p1, s, hPt)).Append("f\n");
                }
            }
            else if (lo.Style == "BOTTOM_CARD") {
                using (GraphicsPath topP = CreatePartialRoundedRectPath(lo.LeftX, lo.LeftY, lo.LeftW, lo.LeftH, lo.OuterR, lo.OuterR, 0f, 0f))
                using (GraphicsPath innerP = CreatePartialRoundedRectPath(lo.InnerX, lo.InnerY, lo.InnerSize, lo.InnerSize, lo.InnerR, lo.InnerR, lo.InnerR, lo.InnerR)) {
                    if (opt.TransparentBg) {
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}{2}f*\n", fgCmyk, GraphicsPathToPdfOps(topP, s, hPt), GraphicsPathToPdfOps(innerP, s, hPt));
                    } else {
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", fgCmyk, GraphicsPathToPdfOps(topP, s, hPt));
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", bgCmyk, GraphicsPathToPdfOps(innerP, s, hPt));
                        double gapY = hPt - (lo.LeftH + lo.GapW) * s;
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n0 {1:0.###} {2:0.###} {3:0.###} re f\n", bgCmyk, gapY, wPt, lo.GapW * s);
                    }
                }
                using (GraphicsPath tabP = CreatePartialRoundedRectPath(lo.TabX, lo.TabY, lo.TabW, lo.TabH, 0f, 0f, lo.OuterR, lo.OuterR))
                    ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", accCmyk, GraphicsPathToPdfOps(tabP, s, hPt));

                string l1 = (opt.LabelLine1 ?? "").Trim(), l2 = (opt.LabelLine2 ?? "").Trim();
                bool has1 = l1.Length > 0, has2 = l2.Length > 0;
                float tabMidX = lo.TabX + lo.TabW * 0.5f, tabMidY = lo.TabY + lo.TabH * 0.5f;
                float maxSpan = lo.TabW - lo.OuterR * 1.4f;
                ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n", txtCmyk);
                if (has1 && has2) {
                    using (GraphicsPath p1 = BuildRotatedTextPath(l1, lblFont, FontStyle.Bold, tabMidX, tabMidY - lo.TabH * 0.185f, lo.TabH * 0.27f, maxSpan, 0f))
                        ps.Append(GraphicsPathToPdfOps(p1, s, hPt)).Append("f\n");
                    using (GraphicsPath p2 = BuildRotatedTextPath(l2, lblFont, FontStyle.Regular, tabMidX, tabMidY + lo.TabH * 0.205f, lo.TabH * 0.20f, maxSpan, 0f))
                        ps.Append(GraphicsPathToPdfOps(p2, s, hPt)).Append("f\n");
                } else if (has1 || has2) {
                    using (GraphicsPath p1 = BuildRotatedTextPath(has1 ? l1 : l2, lblFont, FontStyle.Bold, tabMidX, tabMidY, lo.TabH * 0.32f, maxSpan, 0f))
                        ps.Append(GraphicsPathToPdfOps(p1, s, hPt)).Append("f\n");
                }
            }
            else if (!opt.TransparentBg) {
                ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n0 0 {1:0.###} {2:0.###} re f\n", bgCmyk, wPt, hPt);
            }

            // QR Modules (Pure CMYK vector rects or circles)
            ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n", fgCmyk);
            double mp = lo.ModPx * s;
            for (int y = 0; y < qr.Size; y++)
                for (int x = 0; x < qr.Size; x++) {
                    if (!qr.Modules[y, x]) continue;
                    double rx = (lo.QrDrawX + x * lo.ModPx) * s;
                    double ry = hPt - ((lo.QrDrawY + (y + 1) * lo.ModPx) * s);
                    if (opt.RoundedDots && !IsInFinderZone(x, y, qr.Size)) {
                        double rad = mp * 0.43;
                        double cx = rx + mp * 0.5, cy = ry + mp * 0.5;
                        double k = rad * 0.55228475;
                        ps.AppendFormat(CultureInfo.InvariantCulture,
                            "{0:0.###} {1:0.###} m {2:0.###} {1:0.###} {3:0.###} {4:0.###} {3:0.###} {5:0.###} c {3:0.###} {6:0.###} {2:0.###} {7:0.###} {0:0.###} {7:0.###} c {8:0.###} {7:0.###} {9:0.###} {6:0.###} {9:0.###} {5:0.###} c {9:0.###} {4:0.###} {8:0.###} {1:0.###} {0:0.###} {1:0.###} c f\n",
                            cx, cy + rad, cx + k, cx + rad, cy + k, cy, cy - k, cy - rad, cx - k, cx - rad);
                    } else {
                        ps.AppendFormat(CultureInfo.InvariantCulture, "{0:0.###} {1:0.###} {2:0.###} {2:0.###} re f\n", rx, ry, mp + 0.04);
                    }
                }

            if (logoBmp != null) {
                using (GraphicsPath lp = CreatePartialRoundedRectPath(lo.LogoBoxX, lo.LogoBoxY, lo.LogoBoxSize, lo.LogoBoxSize, lo.LogoBoxR, lo.LogoBoxR, lo.LogoBoxR, lo.LogoBoxR))
                    ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", bgCmyk, GraphicsPathToPdfOps(lp, s, hPt));
                float pad = lo.LogoBoxSize * 0.13f;
                float avail = lo.LogoBoxSize - pad * 2f;
                float ratio = Math.Min(avail / logoBmp.Width, avail / logoBmp.Height);
                double dw = logoBmp.Width * ratio * s, dh = logoBmp.Height * ratio * s;
                double lx = (lo.LogoBoxX + (lo.LogoBoxSize - logoBmp.Width * ratio) * 0.5f) * s;
                double ly = hPt - ((lo.LogoBoxY + (lo.LogoBoxSize - logoBmp.Height * ratio) * 0.5f) * s + dh);
                ps.AppendFormat(CultureInfo.InvariantCulture, "q\n{0:0.###} 0 0 {1:0.###} {2:0.###} {3:0.###} cm\n/Im1 Do\nQ\n", dw, dh, lx, ly);
            }

            if (!isCard && lo.CapH > 0) {
                using (GraphicsPath capGp = BuildRotatedTextPath(caption.Trim(), lblFont, FontStyle.Bold, lo.TotalW * 0.5f, lo.TotalW + lo.CapH * 0.48f, lo.CapH * 0.42f, lo.TotalW * 0.9f, 0f)) {
                    string ops = GraphicsPathToPdfOps(capGp, s, hPt);
                    if (ops.Length > 0) ps.AppendFormat(CultureInfo.InvariantCulture, "{0} k\n{1}f\n", fgCmyk, ops);
                }
            }

            ps.Append("Q\n");
            return BuildSinglePagePdf(lo.PhysWmm, lo.PhysHmm, ps.ToString(), logoBmp, bgCol);
        } finally {
            if (logoBmp != null) logoBmp.Dispose();
        }
    }
}
"@ -ErrorAction SilentlyContinue
}

$script:QRState = @{
    Initialized     = $false
    MainWindow      = $null
    Ui              = $null
    RootDir         = $null
    LastQr          = $null
    LastBc          = $null
    LastMode        = "QR"
    LastPayload     = ""
    LastFgHex       = "#142B5E"
    LastBgHex       = "#FFFFFF"
    LastAccentHex   = "#E31E24"
    LastQrFgSaved   = "#142B5E"
    LastBcFgSaved   = "#000000"
    LastRounded     = $false
    LastTransparent = $false
    LastCaption     = ""
    LastLogoPath    = ""
    LastBcOpt       = $null
    LastQrOpt       = $null
}

$script:BarcodeSamples = @{
    EAN13   = @{ Sample="520600000321";                   Hint="EAN-13 (12 ψηφία → αυτόματο 13ο check digit):" }
    EAN8    = @{ Sample="5201234";                        Hint="EAN-8 (7 ψηφία → αυτόματο 8ο check digit):" }
    GS1128  = @{ Sample="(01)05206000003217(10)B2604(17)281231"; Hint="GS1-128 ((01) GTIN + (10) Batch + (17) Λήξη YYMMDD):" }
    ITF14   = @{ Sample="1520123456789";                  Hint="ITF-14 (13 ψηφία → αυτόματο 14ο | Κούτες GS1):" }
    UPCA    = @{ Sample="03600029145";                    Hint="UPC-A (11 ψηφία → αυτόματο 12ο | ΗΠΑ / Amazon):" }
    UPCE    = @{ Sample="0425261";                        Hint="UPC-E (6 ή 7 ψηφία ξεκινώντας με 0/1):" }
    ISBN13  = @{ Sample="978-960-123-456";                Hint="ISBN-13 (Βιβλία — 978/979, αυτόματο 13ο):" }
    ISSN    = @{ Sample="1234-5679";                      Hint="ISSN (Περιοδικά — 7 ή 8 ψηφία):" }
    CODE128 = @{ Sample="NG-2026-001";                    Hint="Code 128 Auto B/C (SKU, Αποθήκη, Courier):" }
    CODE39  = @{ Sample="NG-2026";                        Hint="Code 39 (A-Z, 0-9, -, ., $, /, +, %):" }
}

function Parse-HexColorSafe {
    param([string]$Hex, [System.Drawing.Color]$Fallback)
    if (-not $Hex) { return $Fallback }
    $h = $Hex.Trim().TrimStart('#')
    if ($h -match '^[0-9A-Fa-f]{6}$') {
        return [System.Drawing.Color]::FromArgb(
            255,
            [Convert]::ToInt32($h.Substring(0,2), 16),
            [Convert]::ToInt32($h.Substring(2,2), 16),
            [Convert]::ToInt32($h.Substring(4,2), 16)
        )
    }
    return $Fallback
}

function Set-SwatchColor {
    param($BorderCtrl, [string]$Hex, [string]$FallbackHex)
    if (-not $BorderCtrl) { return }
    $useHex = if ($Hex -match '^#[0-9A-Fa-f]{6}$') { $Hex } else { $FallbackHex }
    try {
        $BorderCtrl.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($useHex)
    } catch {}
}

function Get-CurrentBarcodeOptions {
    $ui = $script:QRState.Ui
    $opt = New-Object NillyQrBarcodeEngineV4+BarcodeRenderOptions
    if ($ui.CmbBCStyle -and $ui.CmbBCStyle.SelectedItem) {
        $opt.Style = [string]$ui.CmbBCStyle.SelectedItem.Tag
    }
    if ($ui.TxtBCBatchLabel) {
        $opt.BatchLabel = $ui.TxtBCBatchLabel.Text.Trim()
    }
    if ($ui.CmbBCScale -and $ui.CmbBCScale.SelectedItem) {
        $opt.ScalePercent = [int]$ui.CmbBCScale.SelectedItem.Tag
    }
    if ($ui.CmbBCHeight -and $ui.CmbBCHeight.SelectedItem) {
        $opt.HeightMode = [string]$ui.CmbBCHeight.SelectedItem.Tag
    }
    if ($ui.CmbBCBwr -and $ui.CmbBCBwr.SelectedItem) {
        $opt.BwrMm = [double]::Parse([string]$ui.CmbBCBwr.SelectedItem.Tag, [System.Globalization.CultureInfo]::InvariantCulture)
    }
    $bgRaw = if ($ui.TxtQRBg) { $ui.TxtQRBg.Text.Trim() } else { "#FFFFFF" }
    $bgEmpty = ([string]::IsNullOrWhiteSpace($bgRaw) -or $bgRaw -eq "#" -or $bgRaw -eq "none" -or $bgRaw -eq "transparent")
    $opt.TransparentBg = $bgEmpty -or ($ui.ChkQRTransparent -and [bool]$ui.ChkQRTransparent.IsChecked)
    return $opt
}

function Get-CurrentQrOptions {
    $ui = $script:QRState.Ui
    $opt = New-Object NillyQrBarcodeEngineV4+QrRenderOptions
    if ($ui.CmbQRStyle -and $ui.CmbQRStyle.SelectedItem) {
        $opt.Style = [string]$ui.CmbQRStyle.SelectedItem.Tag
    }
    $acc = if ($ui.TxtQRAccent) { $ui.TxtQRAccent.Text.Trim() } else { "#E31E24" }
    if ($acc -notmatch '^#[0-9A-Fa-f]{6}$') { $acc = $script:QRState.LastFgHex }
    $opt.AccentHex = $acc
    if ($ui.TxtQRLine1) { $opt.LabelLine1 = $ui.TxtQRLine1.Text.Trim() }
    if ($ui.TxtQRLine2) { $opt.LabelLine2 = $ui.TxtQRLine2.Text.Trim() }
    if ($ui.CmbQRSizeMm -and $ui.CmbQRSizeMm.SelectedItem) {
        $opt.SizeMm = [double]::Parse([string]$ui.CmbQRSizeMm.SelectedItem.Tag, [System.Globalization.CultureInfo]::InvariantCulture)
    }
    $opt.RoundedDots = ($ui.ChkQRRounded -and [bool]$ui.ChkQRRounded.IsChecked)
    $bgRaw = if ($ui.TxtQRBg) { $ui.TxtQRBg.Text.Trim() } else { "#FFFFFF" }
    $bgEmpty = ([string]::IsNullOrWhiteSpace($bgRaw) -or $bgRaw -eq "#" -or $bgRaw -eq "none" -or $bgRaw -eq "transparent")
    $opt.TransparentBg = $bgEmpty -or ($ui.ChkQRTransparent -and [bool]$ui.ChkQRTransparent.IsChecked)
    $opt.LogoPath = $script:QRState.LastLogoPath
    return $opt
}

function Update-BarcodeStyleControls {
    param([bool]$ApplySmartHeight = $false)
    $ui = $script:QRState.Ui
    if (-not $ui.CmbBCStyle -or -not $ui.CmbBCStyle.SelectedItem) { return }
    $st = [string]$ui.CmbBCStyle.SelectedItem.Tag
    if ($ui.PanelBCBatchField) {
        $ui.PanelBCBatchField.Visibility = if ($st -eq "PACKAGING_BATCH") { 'Visible' } else { 'Collapsed' }
    }
    if ($ApplySmartHeight -and $ui.CmbBCHeight) {
        $targetH = if ($st -eq "PACKAGING_BATCH" -or $st -eq "PACKAGING_BOX") { "COMPACT" } else { "STANDARD" }
        for ($i = 0; $i -lt $ui.CmbBCHeight.Items.Count; $i++) {
            if ([string]$ui.CmbBCHeight.Items[$i].Tag -eq $targetH) {
                $ui.CmbBCHeight.SelectedIndex = $i
                break
            }
        }
    }
}

function Update-QrStyleControls {
    $ui = $script:QRState.Ui
    if (-not $ui.CmbQRStyle -or -not $ui.CmbQRStyle.SelectedItem) { return }
    $st = [string]$ui.CmbQRStyle.SelectedItem.Tag
    $isCard = ($st -eq "SIDE_CARD" -or $st -eq "BOTTOM_CARD")
    if ($ui.PanelQRCardLabels) { $ui.PanelQRCardLabels.Visibility = if ($isCard) { 'Visible' } else { 'Collapsed' } }
    if ($ui.PanelQRAccent)     { $ui.PanelQRAccent.Visibility     = if ($isCard) { 'Visible' } else { 'Collapsed' } }
    if ($ui.PanelQRCaptionRow) { $ui.PanelQRCaptionRow.Visibility = if ($isCard) { 'Collapsed' } else { 'Visible' } }
}

function Convert-BitmapToWpfImage {
    param([System.Drawing.Bitmap]$Bmp)
    $ms = New-Object System.IO.MemoryStream
    $Bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $ms.Position = 0
    $bi = New-Object System.Windows.Media.Imaging.BitmapImage
    $bi.BeginInit()
    $bi.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
    $bi.StreamSource = $ms
    $bi.EndInit()
    $bi.Freeze()
    $ms.Dispose()
    return $bi
}

function Build-QrPayloadFromUi {
    $ui = $script:QRState.Ui
    $tpl = $ui.CmbQRTpl.SelectedItem.Tag
    switch ($tpl) {
        "URL" { return $ui.TxtQRMain.Text.Trim() }
        "VCARD" {
            $name  = $ui.TxtQRMain.Text.Trim()
            $phone = $ui.TxtQRExtra1.Text.Trim()
            $email = $ui.TxtQRExtra2.Text.Trim()
            $site  = $ui.TxtQRExtra3.Text.Trim()
            $lines = @("BEGIN:VCARD","VERSION:3.0","FN:$name","N:;$name;;;")
            if ($phone) { $lines += "TEL;TYPE=CELL,VOICE:$phone" }
            if ($email) { $lines += "EMAIL;TYPE=INTERNET:$email" }
            if ($site)  { $lines += "URL:$site" }
            $lines += "END:VCARD"
            return ($lines -join "`r`n")
        }
        "WIFI" {
            $ssid = ($ui.TxtQRMain.Text.Trim() -replace '([\\;,":])','\$1')
            $pass = ($ui.TxtQRExtra1.Text.Trim() -replace '([\\;,":])','\$1')
            $enc  = if ($pass) { "WPA" } else { "nopass" }
            return "WIFI:T:$enc;S:$ssid;P:$pass;;"
        }
        "PHONE" { return "tel:$(($ui.TxtQRMain.Text.Trim() -replace '[^0-9+]',''))" }
        "WHATSAPP" {
            $num = ($ui.TxtQRMain.Text.Trim() -replace '[^0-9]','')
            $msg = [Uri]::EscapeDataString($ui.TxtQRExtra1.Text.Trim())
            if ($msg) { return "https://wa.me/$num?text=$msg" }
            return "https://wa.me/$num"
        }
        default { return $ui.TxtQRMain.Text.Trim() }
    }
}

function Invoke-IncrementBarcode {
    $ui = $script:QRState.Ui
    $bfmt = [string]$ui.CmbBCFormat.SelectedItem.Tag
    $raw  = $ui.TxtQRMain.Text.Trim()
    if (-not $raw) { return }
    try {
        if ($bfmt -in @("EAN13","EAN8","UPCA","ITF14","ISBN13")) {
            $baseLen = switch ($bfmt) { "EAN13" {12} "ISBN13" {12} "EAN8" {7} "UPCA" {11} "ITF14" {13} }
            $digits = ($raw -replace '[^0-9]','')
            if ($digits.Length -lt $baseLen) { $ui.TxtQRStatus.Text = "Χρειάζονται τουλάχιστον $baseLen ψηφία για +1."; return }
            $baseStr = $digits.Substring(0, $baseLen)
            $nextVal = ([int64]$baseStr) + 1
            $nextBase = $nextVal.ToString().PadLeft($baseLen, '0')
            $bc = [NillyQrBarcodeEngineV4]::EncodeBarcode($nextBase, $bfmt)
            $ui.TxtQRMain.Text = $bc.NormalizedText
            Invoke-NillyGenerateCode
        } else {
            $m = [regex]::Match($raw, '(\d+)(?!.*\d)')
            if ($m.Success) {
                $numStr = $m.Groups[1].Value
                $nextNum = (([int64]$numStr) + 1).ToString().PadLeft($numStr.Length, '0')
                $ui.TxtQRMain.Text = $raw.Substring(0, $m.Index) + $nextNum + $raw.Substring($m.Index + $m.Length)
                Invoke-NillyGenerateCode
            } else {
                $ui.TxtQRStatus.Text = "Δεν βρέθηκε αριθμός στο τέλος για +1."
            }
        }
    } catch {
        $ui.TxtQRStatus.Text = "Προσοχή (+1): $($_.Exception.Message)"
    }
}

function Update-QrTemplateFields {
    param([bool]$FillSampleIfSwitching = $false)
    $ui = $script:QRState.Ui
    $mode = $ui.CmbQRMode.SelectedItem.Tag

    if ($FillSampleIfSwitching -and $mode -ne $script:QRState.LastMode) {
        if ($script:QRState.LastMode -eq "QR") {
            $script:QRState.LastQrFgSaved = $ui.TxtQRFg.Text.Trim()
            $ui.TxtQRFg.Text = $script:QRState.LastBcFgSaved
        } else {
            $script:QRState.LastBcFgSaved = $ui.TxtQRFg.Text.Trim()
            $ui.TxtQRFg.Text = $script:QRState.LastQrFgSaved
        }
    }

    if ($mode -eq "QR") {
        $ui.PanelQROptions.Visibility      = 'Visible'
        $ui.PanelBCOptions.Visibility      = 'Collapsed'
        $ui.PanelQRCardStyle.Visibility    = 'Visible'
        $ui.PanelQRExtras.Visibility       = 'Visible'
        $ui.PanelQRPresets.Visibility      = 'Visible'
        $ui.PanelBCPrintOptions.Visibility = 'Collapsed'
        $ui.BtnQRSample.Visibility         = 'Collapsed'
        $ui.BtnQRNextCode.Visibility       = 'Collapsed'
        Update-QrStyleControls
        $tpl = $ui.CmbQRTpl.SelectedItem.Tag
        $ui.RowQRExtra1.Visibility = 'Collapsed'
        $ui.RowQRExtra2.Visibility = 'Collapsed'
        $ui.RowQRExtra3.Visibility = 'Collapsed'
        switch ($tpl) {
            "URL"      { $ui.LblQRMain.Text = "URL / Website:"; if ($FillSampleIfSwitching -and $ui.TxtQRMain.Text -notmatch '^https?://') { $ui.TxtQRMain.Text = "https://nillygraphics.com/" } }
            "VCARD"    { $ui.LblQRMain.Text = "Όνομα / Brand (vCard 3.0):"; $ui.LblQRExtra1.Text = "Τηλέφωνο (+30...):"; $ui.LblQRExtra2.Text = "Email:"; $ui.LblQRExtra3.Text = "Website:"; $ui.RowQRExtra1.Visibility='Visible'; $ui.RowQRExtra2.Visibility='Visible'; $ui.RowQRExtra3.Visibility='Visible' }
            "WIFI"     { $ui.LblQRMain.Text = "Όνομα Wi-Fi (SSID):"; $ui.LblQRExtra1.Text = "Κωδικός Wi-Fi:"; $ui.RowQRExtra1.Visibility='Visible' }
            "PHONE"    { $ui.LblQRMain.Text = "Τηλέφωνο (+30...):" }
            "WHATSAPP" { $ui.LblQRMain.Text = "WhatsApp χωρίς + (3069...):"; $ui.LblQRExtra1.Text = "Μήνυμα (προαιρετικό):"; $ui.RowQRExtra1.Visibility='Visible' }
            default    { $ui.LblQRMain.Text = "Κείμενο:" }
        }
    } else {
        $ui.PanelQROptions.Visibility      = 'Collapsed'
        $ui.PanelBCOptions.Visibility      = 'Visible'
        $ui.PanelQRCardStyle.Visibility    = 'Collapsed'
        $ui.PanelQRExtras.Visibility       = 'Collapsed'
        $ui.PanelQRPresets.Visibility      = 'Collapsed'
        $ui.PanelQRAccent.Visibility       = 'Collapsed'
        $ui.PanelQRCaptionRow.Visibility   = 'Collapsed'
        $ui.PanelBCPrintOptions.Visibility = 'Visible'
        $ui.BtnQRSample.Visibility         = 'Visible'
        $ui.BtnQRNextCode.Visibility       = 'Visible'
        $ui.RowQRExtra1.Visibility         = 'Collapsed'
        $ui.RowQRExtra2.Visibility         = 'Collapsed'
        $ui.RowQRExtra3.Visibility         = 'Collapsed'
        Update-BarcodeStyleControls -ApplySmartHeight $false
        $bfmt = $ui.CmbBCFormat.SelectedItem.Tag
        $meta = $script:BarcodeSamples[$bfmt]
        if ($meta) {
            $ui.LblQRMain.Text = $meta.Hint
            if ($FillSampleIfSwitching) {
                $ui.TxtQRMain.Text = $meta.Sample
                if ($ui.TxtQRCaption.Text.Trim() -eq "nillygraphics.com") { $ui.TxtQRCaption.Text = "" }
            }
        }
    }
}

function Invoke-NillyGenerateCode {
    $ui = $script:QRState.Ui
    $mode = $ui.CmbQRMode.SelectedItem.Tag
    $fgHex = $ui.TxtQRFg.Text.Trim(); if ($fgHex -notmatch '^#[0-9A-Fa-f]{6}$') { $fgHex = "#000000" }
    $bgRaw = $ui.TxtQRBg.Text.Trim()
    $bgEmpty = ([string]::IsNullOrWhiteSpace($bgRaw) -or $bgRaw -eq "#" -or $bgRaw -eq "none" -or $bgRaw -eq "transparent")
    $bgHex = if ($bgRaw -match '^#[0-9A-Fa-f]{6}$') { $bgRaw } else { "#FFFFFF" }
    $accHex = if ($ui.TxtQRAccent -and $ui.TxtQRAccent.Text.Trim() -match '^#[0-9A-Fa-f]{6}$') { $ui.TxtQRAccent.Text.Trim() } else { $fgHex }

    Set-SwatchColor $ui.SwatchQRFg $fgHex "#000000"
    Set-SwatchColor $ui.SwatchQRBg $bgHex "#FFFFFF"
    Set-SwatchColor $ui.SwatchQRAccent $accHex $fgHex

    $fgCol = Parse-HexColorSafe $fgHex ([System.Drawing.Color]::Black)
    $bgCol = Parse-HexColorSafe $bgHex ([System.Drawing.Color]::White)
    $caption = if ($ui.TxtQRCaption) { $ui.TxtQRCaption.Text.Trim() } else { "" }
    $rounded = [bool]$ui.ChkQRRounded.IsChecked
    $transparentBg = $bgEmpty -or ($ui.ChkQRTransparent -and [bool]$ui.ChkQRTransparent.IsChecked)

    $script:QRState.LastMode        = $mode
    $script:QRState.LastFgHex       = $fgHex
    $script:QRState.LastBgHex       = $bgHex
    $script:QRState.LastAccentHex   = $accHex
    $script:QRState.LastRounded     = $rounded
    $script:QRState.LastTransparent = $transparentBg
    $script:QRState.LastCaption     = $caption

    $lumFg = 0.2126 * $fgCol.R + 0.7152 * $fgCol.G + 0.0722 * $fgCol.B
    $lumBg = 0.2126 * $bgCol.R + 0.7152 * $bgCol.G + 0.0722 * $bgCol.B
    $warn = if (-not $transparentBg -and [math]::Abs($lumBg - $lumFg) -lt 90) { " ⚠ Χαμηλή αντίθεση!" } else { "" }

    try {
        if ($mode -eq "QR") {
            $payload = Build-QrPayloadFromUi
            if ([string]::IsNullOrWhiteSpace($payload)) { $ui.TxtQRStatus.Text = "Γράψε πρώτα URL ή δεδομένα."; return }
            $ecc = [int]$ui.CmbQREcc.SelectedItem.Tag
            if ($script:QRState.LastLogoPath -and $ecc -lt 2) { $ecc = 2 } # Auto-protect scan reliability when logo is active
            $qr = [NillyQrBarcodeEngineV4]::EncodeQr($payload, $ecc)
            $qOpt = Get-CurrentQrOptions
            $bmp = [NillyQrBarcodeEngineV4]::RenderQrBitmap($qr, 560, $fgCol, $bgCol, $qOpt, $caption)
            $ui.ImgQRPreview.Source = Convert-BitmapToWpfImage $bmp
            $bmp.Dispose()

            $script:QRState.LastQr = $qr; $script:QRState.LastBc = $null; $script:QRState.LastBcOpt = $null; $script:QRState.LastQrOpt = $qOpt; $script:QRState.LastPayload = $payload
            $dimsMm = [NillyQrBarcodeEngineV4]::GetQrPhysicalDimsText($qr, $qOpt, $caption)
            $eccLbl = @('L','M','Q','H')[$ecc]
            $trLbl = if ($qOpt.TransparentBg) { " · Χωρίς φόντο" } else { "" }
            $ui.TxtQRMeta.Text = "QR v$($qr.Version) · ECC $eccLbl · $dimsMm$trLbl"
            $ui.TxtQRStatus.Text = "Έτοιμο ($dimsMm) — Vector SVG, CMYK PDF (K100) & 300-DPI PNG.$warn"
        } else {
            $bfmt = $ui.CmbBCFormat.SelectedItem.Tag
            $raw  = $ui.TxtQRMain.Text.Trim()
            $bc   = [NillyQrBarcodeEngineV4]::EncodeBarcode($raw, $bfmt)
            $opt  = Get-CurrentBarcodeOptions
            $bmp  = [NillyQrBarcodeEngineV4]::RenderBarcodeBitmap($bc, 6, $fgCol, $bgCol, $caption, $opt)
            $ui.ImgQRPreview.Source = Convert-BitmapToWpfImage $bmp
            $bmp.Dispose()

            $script:QRState.LastBc = $bc; $script:QRState.LastQr = $null; $script:QRState.LastBcOpt = $opt; $script:QRState.LastQrOpt = $null; $script:QRState.LastPayload = $bc.NormalizedText
            $dimsMm = [NillyQrBarcodeEngineV4]::GetPhysicalDimsText($bc, $opt, $caption)
            $bwrLbl = if ($opt.BwrMm -gt 0) { " · BWR $($opt.BwrMm)" } else { "" }
            $trLbl = if ($opt.TransparentBg) { " · Χωρίς φόντο" } else { "" }
            $ui.TxtQRMeta.Text = "$($bc.Format) · $($bc.NormalizedText) · $dimsMm$bwrLbl$trLbl"
            $ui.TxtQRStatus.Text = "Έγκυρο $($bc.Format) ($($bc.NormalizedText)) — $dimsMm! Outlined SVG, CMYK K100 PDF & 300-DPI PNG.$warn"
        }
    } catch {
        $ui.TxtQRStatus.Text = "Προσοχή: $($_.Exception.Message)"
    }
}

function Show-NillyBatchExportDialog {
    $ui = $script:QRState.Ui
    $mode = $script:QRState.LastMode
    $curFmt = if ($mode -eq "QR") { "QR" } else { [string]$ui.CmbBCFormat.SelectedItem.Tag }
    $sampleList = if ($mode -eq "QR") {
        "Chalk-Paint-Terracotta;https://nillygraphics.com/product-1`r`nChalk-Paint-Navy;https://nillygraphics.com/product-2"
    } elseif ($curFmt -eq "GS1128") {
        "Pallet-01;(01)05206000003217(10)B2604(17)281231`r`nPallet-02;(01)05206000003224(10)B2605(17)281231"
    } else {
        "Chalk-750ml;520600000321`r`nChalk-3L;520600000322`r`nChalk-10L;520600000323"
    }

    [xml]$dlgXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Μαζική Παραγωγή ($curFmt) — Nilly QR &amp; Barcode Pro"
        Width="560" Height="450" WindowStartupLocation="CenterOwner" ResizeMode="CanResize"
        Background="#181A1B" Foreground="#F2F4F7" FontFamily="Segoe UI">
    <Grid Margin="16">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <StackPanel Grid.Row="0" Margin="0,0,0,10">
            <TextBlock Text="Μαζική Εξαγωγή ($curFmt)" FontSize="16" FontWeight="SemiBold" Foreground="#F2F4F7"/>
            <TextBlock Text="1 γραμμή ανά κωδικό: Όνομα;Κωδικός (ή μόνο Κωδικός). Χρησιμοποιεί το τωρινό στυλ, χρώματα &amp; κλίμακα." FontSize="11.5" Foreground="#8B919A" TextWrapping="Wrap" Margin="0,3,0,0"/>
        </StackPanel>
        <TextBox x:Name="TxtBatchInput" Grid.Row="1" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
                 Background="#111315" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#323539" BorderThickness="1" Padding="10" FontFamily="Consolas" FontSize="12"/>
        <StackPanel Grid.Row="2" Orientation="Horizontal" Margin="0,10,0,10">
            <CheckBox x:Name="ChkBatchSvg" Content="Vector SVG" IsChecked="True" Foreground="#E5E7EB" Margin="0,0,16,0"/>
            <CheckBox x:Name="ChkBatchPdf" Content="PDF (CMYK K100)" IsChecked="True" Foreground="#E5E7EB" Margin="0,0,16,0"/>
            <CheckBox x:Name="ChkBatchPng" Content="PNG (300 DPI)" IsChecked="False" Foreground="#E5E7EB" Margin="0,0,16,0"/>
            <Button x:Name="BtnBatchLoadCsv" Content="Φόρτωση CSV/TXT..." Padding="10,4" Background="#282B2E" Foreground="#E5E7EB" BorderBrush="#3C4045"/>
        </StackPanel>
        <DockPanel Grid.Row="3">
            <StackPanel Orientation="Horizontal" DockPanel.Dock="Right">
                <Button x:Name="BtnBatchCancel" Content="Άκυρο" Padding="14,7" Margin="0,0,8,0" Background="#282B2E" Foreground="#E5E7EB" BorderBrush="#3C4045"/>
                <Button x:Name="BtnBatchRun" Content="Εξαγωγή σε φάκελο..." Padding="16,7" Background="#FC961F" Foreground="#111315" FontWeight="SemiBold" BorderThickness="0"/>
            </StackPanel>
            <TextBlock x:Name="TxtBatchResult" Text="" VerticalAlignment="Center" FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap"/>
        </DockPanel>
    </Grid>
</Window>
"@
    $reader = New-Object System.Xml.XmlNodeReader $dlgXaml
    $win = [Windows.Markup.XamlReader]::Load($reader)
    if ($script:QRState.MainWindow) { $win.Owner = $script:QRState.MainWindow }
    $txtIn  = $win.FindName("TxtBatchInput")
    $chkSvg = $win.FindName("ChkBatchSvg")
    $chkPdf = $win.FindName("ChkBatchPdf")
    $chkPng = $win.FindName("ChkBatchPng")
    $btnCsv = $win.FindName("BtnBatchLoadCsv")
    $btnRun = $win.FindName("BtnBatchRun")
    $btnCan = $win.FindName("BtnBatchCancel")
    $txtRes = $win.FindName("TxtBatchResult")
    $txtIn.Text = $sampleList

    $btnCan.Add_Click({ $win.Close() })
    $btnCsv.Add_Click({
        $od = New-Object Microsoft.Win32.OpenFileDialog
        $od.Filter = "CSV / Text (*.csv;*.txt)|*.csv;*.txt|All files (*.*)|*.*"
        if ($od.ShowDialog() -eq $true) {
            $txtIn.Text = [System.IO.File]::ReadAllText($od.FileName, [System.Text.Encoding]::UTF8)
        }
    })
    $btnRun.Add_Click({
        $lines = @($txtIn.Text -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
        if ($lines.Count -eq 0) { $txtRes.Text = "Δεν υπάρχουν γραμμές."; return }
        $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
        $fbd.Description = "Επίλεξε φάκελο εξαγωγής για τα $($lines.Count) αρχεία"
        if ($fbd.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
        $outDir = $fbd.SelectedPath
        $fgHex = $script:QRState.LastFgHex
        $bgHex = $script:QRState.LastBgHex
        $fgCol = Parse-HexColorSafe $fgHex ([System.Drawing.Color]::Black)
        $bgCol = Parse-HexColorSafe $bgHex ([System.Drawing.Color]::White)
        $cap   = $script:QRState.LastCaption
        $ok = 0; $err = 0

        for ($idx = 0; $idx -lt $lines.Count; $idx++) {
            $ln = $lines[$idx]
            $parts = $ln -split '[;,\t]', 2
            $namePart = if ($parts.Count -eq 2) { $parts[0].Trim() } else { "" }
            $codePart = if ($parts.Count -eq 2) { $parts[1].Trim() } else { $parts[0].Trim() }
            if (-not $codePart) { continue }
            $safeBase = if ($namePart) { ($namePart -replace '[^a-zA-Z0-9_\-\u0370-\u03FF]','_') } else { "code_$($idx+1)" }
            try {
                if ($mode -eq "QR") {
                    $ecc = [int]$ui.CmbQREcc.SelectedItem.Tag
                    $qOpt = Get-CurrentQrOptions
                    $qr = [NillyQrBarcodeEngineV4]::EncodeQr($codePart, $ecc)
                    $basePath = Join-Path $outDir $safeBase
                    if ($chkSvg.IsChecked) {
                        $svg = [NillyQrBarcodeEngineV4]::RenderQrSvg($qr, $fgHex, $bgHex, $qOpt, $cap)
                        [System.IO.File]::WriteAllText("$basePath.svg", $svg, [System.Text.UTF8Encoding]::new($false))
                    }
                    if ($chkPdf.IsChecked) {
                        $pdf = [NillyQrBarcodeEngineV4]::RenderQrPdf($qr, $fgHex, $bgHex, $qOpt, $cap)
                        [System.IO.File]::WriteAllBytes("$basePath.pdf", $pdf)
                    }
                    if ($chkPng.IsChecked) {
                        $bmp = [NillyQrBarcodeEngineV4]::RenderQrBitmap($qr, 1800, $fgCol, $bgCol, $qOpt, $cap)
                        $bmp.Save("$basePath.png", [System.Drawing.Imaging.ImageFormat]::Png)
                        $bmp.Dispose()
                    }
                } else {
                    $bOpt = Get-CurrentBarcodeOptions
                    $bc = [NillyQrBarcodeEngineV4]::EncodeBarcode($codePart, $curFmt)
                    $safeCode = ($bc.NormalizedText -replace '[^a-zA-Z0-9_\-]','')
                    $fileStem = if ($namePart) { "${safeBase}_${safeCode}" } else { "$($bc.Format)_${safeCode}" }
                    $basePath = Join-Path $outDir $fileStem
                    if ($chkSvg.IsChecked) {
                        $svg = [NillyQrBarcodeEngineV4]::RenderBarcodeSvg($bc, $fgHex, $bgHex, $cap, $bOpt)
                        [System.IO.File]::WriteAllText("$basePath.svg", $svg, [System.Text.UTF8Encoding]::new($false))
                    }
                    if ($chkPdf.IsChecked) {
                        $pdf = [NillyQrBarcodeEngineV4]::RenderBarcodePdf($bc, $fgHex, $bgHex, $cap, $bOpt)
                        [System.IO.File]::WriteAllBytes("$basePath.pdf", $pdf)
                    }
                    if ($chkPng.IsChecked) {
                        $bmp = [NillyQrBarcodeEngineV4]::RenderBarcodeBitmap($bc, 12, $fgCol, $bgCol, $cap, $bOpt)
                        $bmp.Save("$basePath.png", [System.Drawing.Imaging.ImageFormat]::Png)
                        $bmp.Dispose()
                    }
                }
                $ok++
            } catch { $err++ }
        }
        $txtRes.Text = "Ολοκληρώθηκε: $ok επιτυχείς" + $(if ($err -gt 0) { " ($err σφάλματα)" } else { "" })
        $ui.TxtQRStatus.Text = "Μαζική εξαγωγή: $ok αρχεία στον φάκελο $outDir"
        if ($ok -gt 0) { try { Start-Process explorer.exe $outDir } catch {} }
    })
    [void]$win.ShowDialog()
}

function Load-SavedClientCodes {
    $ui = $script:QRState.Ui
    $dbPath = Join-Path $script:QRState.RootDir "saved_codes.json"
    if (-not (Test-Path $dbPath)) { $ui.ListQRSaved.ItemsSource = @(); return }
    try {
        $raw = Get-Content -Path $dbPath -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($raw)) { $ui.ListQRSaved.ItemsSource = @(); return }
        $ui.ListQRSaved.ItemsSource = @($raw | ConvertFrom-Json)
    } catch { $ui.ListQRSaved.ItemsSource = @() }
}

function Save-CurrentClientCode {
    $ui = $script:QRState.Ui
    if (-not $script:QRState.LastPayload) { $ui.TxtQRStatus.Text = "Δημιούργησε πρώτα ένα QR ή Barcode."; return }
    $label = $ui.TxtQRClientName.Text.Trim()
    if (-not $label) {
        $label = if ($script:QRState.LastCaption) { $script:QRState.LastCaption } else { $script:QRState.LastPayload.Substring(0, [math]::Min(32, $script:QRState.LastPayload.Length)) }
    }
    $dbPath = Join-Path $script:QRState.RootDir "saved_codes.json"
    $list = [System.Collections.Generic.List[object]]::new()
    if (Test-Path $dbPath) {
        try {
            $existing = @(Get-Content -Path $dbPath -Raw -Encoding UTF8 | ConvertFrom-Json)
            foreach ($x in $existing) { if ($x) { [void]$list.Add($x) } }
        } catch {}
    }
    $typeTag = if ($script:QRState.LastMode -eq "QR") { "QR" } else { $ui.CmbBCFormat.SelectedItem.Tag }
    $bcOpt = $script:QRState.LastBcOpt
    $qrOpt = $script:QRState.LastQrOpt
    $list.Insert(0, [PSCustomObject]@{
        Client      = $label
        Type        = $typeTag
        Payload     = $script:QRState.LastPayload
        Caption     = $script:QRState.LastCaption
        Fg          = $script:QRState.LastFgHex
        Bg          = $script:QRState.LastBgHex
        Accent      = $script:QRState.LastAccentHex
        Transparent = $script:QRState.LastTransparent
        QrStyle     = if ($qrOpt) { $qrOpt.Style } else { "" }
        QrLine1     = if ($qrOpt) { $qrOpt.LabelLine1 } else { "" }
        QrLine2     = if ($qrOpt) { $qrOpt.LabelLine2 } else { "" }
        BcStyle     = if ($bcOpt) { $bcOpt.Style } else { "" }
        BatchLabel  = if ($bcOpt) { $bcOpt.BatchLabel } else { "" }
        ScalePct    = if ($bcOpt) { $bcOpt.ScalePercent } else { 100 }
        HeightMode  = if ($bcOpt) { $bcOpt.HeightMode } else { "COMPACT" }
        BwrMm       = if ($bcOpt) { $bcOpt.BwrMm } else { 0.0 }
        Date        = (Get-Date -Format "yyyy-MM-dd HH:mm")
    })
    [System.IO.File]::WriteAllText($dbPath, (ConvertTo-Json -InputObject @($list) -Depth 4), [System.Text.UTF8Encoding]::new($false))
    Load-SavedClientCodes
    $ui.TxtQRStatus.Text = "Αποθηκεύτηκε στο αρχείο πελατών: $label"
}

function Apply-QrColorPreset {
    param([string]$Fg, [string]$Accent, [string]$Bg = "#FFFFFF")
    $ui = $script:QRState.Ui
    $ui.TxtQRFg.Text = $Fg
    if ($ui.TxtQRAccent) { $ui.TxtQRAccent.Text = $Accent }
    $ui.TxtQRBg.Text = $Bg
    Invoke-NillyGenerateCode
}

function Initialize-QrBarcodeTool {
    param(
        [System.Windows.Window]$MainWindow,
        [hashtable]$UiMap,
        [string]$RootDir
    )

    if ($script:QRState.Initialized) { return }
    $script:QRState.Initialized = $true
    $script:QRState.MainWindow  = $MainWindow
    $script:QRState.Ui          = $UiMap
    $script:QRState.RootDir     = $RootDir

    $UiMap.CmbQRMode.Add_SelectionChanged({ Update-QrTemplateFields -FillSampleIfSwitching $true; Invoke-NillyGenerateCode })
    $UiMap.CmbQRTpl.Add_SelectionChanged({ Update-QrTemplateFields -FillSampleIfSwitching $false })
    $UiMap.CmbBCFormat.Add_SelectionChanged({ Update-QrTemplateFields -FillSampleIfSwitching $true; Invoke-NillyGenerateCode })
    if ($UiMap.CmbQRStyle)  { $UiMap.CmbQRStyle.Add_SelectionChanged({ Update-QrStyleControls; Invoke-NillyGenerateCode }) }
    if ($UiMap.CmbQRSizeMm) { $UiMap.CmbQRSizeMm.Add_SelectionChanged({ Invoke-NillyGenerateCode }) }
    if ($UiMap.CmbQREcc)    { $UiMap.CmbQREcc.Add_SelectionChanged({ Invoke-NillyGenerateCode }) }
    if ($UiMap.ChkQRRounded) {
        $UiMap.ChkQRRounded.Add_Checked({ Invoke-NillyGenerateCode })
        $UiMap.ChkQRRounded.Add_Unchecked({ Invoke-NillyGenerateCode })
    }
    if ($UiMap.CmbBCStyle)  { $UiMap.CmbBCStyle.Add_SelectionChanged({ Update-BarcodeStyleControls -ApplySmartHeight $true; Invoke-NillyGenerateCode }) }
    if ($UiMap.CmbBCScale)  { $UiMap.CmbBCScale.Add_SelectionChanged({ Invoke-NillyGenerateCode }) }
    if ($UiMap.CmbBCHeight) { $UiMap.CmbBCHeight.Add_SelectionChanged({ Invoke-NillyGenerateCode }) }
    if ($UiMap.CmbBCBwr)    { $UiMap.CmbBCBwr.Add_SelectionChanged({ Invoke-NillyGenerateCode }) }
    if ($UiMap.ChkQRTransparent) {
        $UiMap.ChkQRTransparent.Add_Checked({ Invoke-NillyGenerateCode })
        $UiMap.ChkQRTransparent.Add_Unchecked({ Invoke-NillyGenerateCode })
    }

    if ($UiMap.BtnQRPresetNavy)   { $UiMap.BtnQRPresetNavy.Add_Click({ Apply-QrColorPreset "#142B5E" "#E31E24" }) }
    if ($UiMap.BtnQRPresetTerra)  { $UiMap.BtnQRPresetTerra.Add_Click({ Apply-QrColorPreset "#A95A58" "#A95A58" }) }
    if ($UiMap.BtnQRPresetBlack)  { $UiMap.BtnQRPresetBlack.Add_Click({ Apply-QrColorPreset "#000000" "#000000" }) }
    if ($UiMap.BtnQRPresetForest) { $UiMap.BtnQRPresetForest.Add_Click({ Apply-QrColorPreset "#1B4332" "#D97706" }) }

    if ($UiMap.BtnQRPickLogo) {
        $UiMap.BtnQRPickLogo.Add_Click({
            $od = New-Object Microsoft.Win32.OpenFileDialog
            $od.Filter = "Εικόνες Logo (*.png;*.jpg;*.jpeg;*.bmp)|*.png;*.jpg;*.jpeg;*.bmp"
            if ($od.ShowDialog() -eq $true) {
                $script:QRState.LastLogoPath = $od.FileName
                $script:QRState.Ui.BtnQRPickLogo.Content = [System.IO.Path]::GetFileNameWithoutExtension($od.FileName).Substring(0, [math]::Min(10, [System.IO.Path]::GetFileNameWithoutExtension($od.FileName).Length))
                if ($script:QRState.Ui.BtnQRClearLogo) { $script:QRState.Ui.BtnQRClearLogo.Visibility = 'Visible' }
                Invoke-NillyGenerateCode
            }
        })
    }
    if ($UiMap.BtnQRClearLogo) {
        $UiMap.BtnQRClearLogo.Add_Click({
            $script:QRState.LastLogoPath = ""
            $script:QRState.Ui.BtnQRPickLogo.Content = "Logo..."
            $script:QRState.Ui.BtnQRClearLogo.Visibility = 'Collapsed'
            Invoke-NillyGenerateCode
        })
    }

    $UiMap.BtnQRGenerate.Add_Click({ Invoke-NillyGenerateCode })
    if ($UiMap.BtnQRNextCode) { $UiMap.BtnQRNextCode.Add_Click({ Invoke-IncrementBarcode }) }
    if ($UiMap.BtnQRBatch)    { $UiMap.BtnQRBatch.Add_Click({ Show-NillyBatchExportDialog }) }

    $UiMap.BtnQRSample.Add_Click({
        $bfmt = $script:QRState.Ui.CmbBCFormat.SelectedItem.Tag
        if ($script:BarcodeSamples[$bfmt]) {
            $script:QRState.Ui.TxtQRMain.Text = $script:BarcodeSamples[$bfmt].Sample
            Invoke-NillyGenerateCode
        }
    })

    $UiMap.BtnQRSaveSvg.Add_Click({
        if (-not $script:QRState.LastQr -and -not $script:QRState.LastBc) { Invoke-NillyGenerateCode }
        $dlg = New-Object Microsoft.Win32.SaveFileDialog
        $dlg.Filter = "Vector SVG (*.svg)|*.svg"
        $dlg.FileName = if ($script:QRState.LastMode -eq "QR") { "nilly-qrcode.svg" } else { "nilly-barcode-$($script:QRState.LastBc.Format)-$(($script:QRState.LastBc.NormalizedText -replace '[^a-zA-Z0-9_\-]','')).svg" }
        if ($dlg.ShowDialog() -eq $true) {
            $svg = if ($script:QRState.LastMode -eq "QR") {
                [NillyQrBarcodeEngineV4]::RenderQrSvg($script:QRState.LastQr, $script:QRState.LastFgHex, $script:QRState.LastBgHex, $script:QRState.LastQrOpt, $script:QRState.LastCaption)
            } else {
                [NillyQrBarcodeEngineV4]::RenderBarcodeSvg($script:QRState.LastBc, $script:QRState.LastFgHex, $script:QRState.LastBgHex, $script:QRState.LastCaption, $script:QRState.LastBcOpt)
            }
            [System.IO.File]::WriteAllText($dlg.FileName, $svg, [System.Text.UTF8Encoding]::new($false))
            $script:QRState.Ui.TxtQRStatus.Text = "Αποθηκεύτηκε Vector SVG: $($dlg.FileName)"
        }
    })

    if ($UiMap.BtnQRSavePdf) {
        $UiMap.BtnQRSavePdf.Add_Click({
            if (-not $script:QRState.LastQr -and -not $script:QRState.LastBc) { Invoke-NillyGenerateCode }
            $dlg = New-Object Microsoft.Win32.SaveFileDialog
            $dlg.Filter = "Print Vector PDF CMYK (*.pdf)|*.pdf"
            $dlg.FileName = if ($script:QRState.LastMode -eq "QR") { "nilly-qrcode-cmyk.pdf" } else { "nilly-barcode-$($script:QRState.LastBc.Format)-$(($script:QRState.LastBc.NormalizedText -replace '[^a-zA-Z0-9_\-]',''))-k100.pdf" }
            if ($dlg.ShowDialog() -eq $true) {
                $pdf = if ($script:QRState.LastMode -eq "QR") {
                    [NillyQrBarcodeEngineV4]::RenderQrPdf($script:QRState.LastQr, $script:QRState.LastFgHex, $script:QRState.LastBgHex, $script:QRState.LastQrOpt, $script:QRState.LastCaption)
                } else {
                    [NillyQrBarcodeEngineV4]::RenderBarcodePdf($script:QRState.LastBc, $script:QRState.LastFgHex, $script:QRState.LastBgHex, $script:QRState.LastCaption, $script:QRState.LastBcOpt)
                }
                [System.IO.File]::WriteAllBytes($dlg.FileName, $pdf)
                $script:QRState.Ui.TxtQRStatus.Text = "Αποθηκεύτηκε Print-Ready CMYK PDF (Pure K100): $($dlg.FileName)"
            }
        })
    }

    $UiMap.BtnQRSavePng.Add_Click({
        if (-not $script:QRState.LastQr -and -not $script:QRState.LastBc) { Invoke-NillyGenerateCode }
        $dlg = New-Object Microsoft.Win32.SaveFileDialog
        $dlg.Filter = "High-Res PNG (*.png)|*.png"
        $dlg.FileName = if ($script:QRState.LastMode -eq "QR") { "nilly-qrcode-300dpi.png" } else { "nilly-barcode-$($script:QRState.LastBc.Format)-$(($script:QRState.LastBc.NormalizedText -replace '[^a-zA-Z0-9_\-]','')).png" }
        if ($dlg.ShowDialog() -eq $true) {
            $fgCol = Parse-HexColorSafe $script:QRState.LastFgHex ([System.Drawing.Color]::Black)
            $bgCol = Parse-HexColorSafe $script:QRState.LastBgHex ([System.Drawing.Color]::White)
            $bmp = if ($script:QRState.LastMode -eq "QR") {
                [NillyQrBarcodeEngineV4]::RenderQrBitmap($script:QRState.LastQr, 1800, $fgCol, $bgCol, $script:QRState.LastQrOpt, $script:QRState.LastCaption)
            } else {
                [NillyQrBarcodeEngineV4]::RenderBarcodeBitmap($script:QRState.LastBc, 12, $fgCol, $bgCol, $script:QRState.LastCaption, $script:QRState.LastBcOpt)
            }
            $bmp.SetResolution(300, 300)
            $bmp.Save($dlg.FileName, [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            $script:QRState.Ui.TxtQRStatus.Text = "Αποθηκεύτηκε High-Res PNG (300 DPI): $($dlg.FileName)"
        }
    })

    $UiMap.BtnQRCopyImg.Add_Click({
        if (-not $script:QRState.LastQr -and -not $script:QRState.LastBc) { Invoke-NillyGenerateCode }
        try {
            $fgCol = Parse-HexColorSafe $script:QRState.LastFgHex ([System.Drawing.Color]::Black)
            $bgCol = Parse-HexColorSafe $script:QRState.LastBgHex ([System.Drawing.Color]::White)
            $bmp = if ($script:QRState.LastMode -eq "QR") {
                [NillyQrBarcodeEngineV4]::RenderQrBitmap($script:QRState.LastQr, 1024, $fgCol, $bgCol, $script:QRState.LastQrOpt, $script:QRState.LastCaption)
            } else {
                [NillyQrBarcodeEngineV4]::RenderBarcodeBitmap($script:QRState.LastBc, 8, $fgCol, $bgCol, $script:QRState.LastCaption, $script:QRState.LastBcOpt)
            }
            $img = Convert-BitmapToWpfImage $bmp
            $bmp.Dispose()
            [System.Windows.Clipboard]::SetImage($img)
            $script:QRState.Ui.TxtQRStatus.Text = "Αντιγράφηκε PNG στο Clipboard!"
        } catch {
            $script:QRState.Ui.TxtQRStatus.Text = "Σφάλμα αντιγραφής εικόνας: $($_.Exception.Message)"
        }
    })

    if ($UiMap.BtnQRCopySvg) {
        $UiMap.BtnQRCopySvg.Add_Click({
            if (-not $script:QRState.LastQr -and -not $script:QRState.LastBc) { Invoke-NillyGenerateCode }
            try {
                $svg = if ($script:QRState.LastMode -eq "QR") {
                    [NillyQrBarcodeEngineV4]::RenderQrSvg($script:QRState.LastQr, $script:QRState.LastFgHex, $script:QRState.LastBgHex, $script:QRState.LastQrOpt, $script:QRState.LastCaption)
                } else {
                    [NillyQrBarcodeEngineV4]::RenderBarcodeSvg($script:QRState.LastBc, $script:QRState.LastFgHex, $script:QRState.LastBgHex, $script:QRState.LastCaption, $script:QRState.LastBcOpt)
                }
                [System.Windows.Clipboard]::SetText($svg)
                $script:QRState.Ui.TxtQRStatus.Text = "Αντιγράφηκε Vector SVG στο Clipboard (Ctrl+V σε Affinity/Figma)!"
            } catch {
                $script:QRState.Ui.TxtQRStatus.Text = "Σφάλμα αντιγραφής SVG: $($_.Exception.Message)"
            }
        })
    }

    $UiMap.BtnQRSaveClient.Add_Click({ Save-CurrentClientCode })
    $UiMap.ListQRSaved.Add_MouseDoubleClick({
        $sel = $script:QRState.Ui.ListQRSaved.SelectedItem
        if (-not $sel) { return }
        if ($sel.Type -eq "QR") {
            $script:QRState.Ui.CmbQRMode.SelectedIndex = 0
            $script:QRState.Ui.CmbQRTpl.SelectedIndex = 5
            if ($sel.QrStyle -and $script:QRState.Ui.CmbQRStyle) {
                for ($i = 0; $i -lt $script:QRState.Ui.CmbQRStyle.Items.Count; $i++) {
                    if ([string]$script:QRState.Ui.CmbQRStyle.Items[$i].Tag -eq $sel.QrStyle) { $script:QRState.Ui.CmbQRStyle.SelectedIndex = $i; break }
                }
            }
            if ($null -ne $sel.QrLine1 -and $script:QRState.Ui.TxtQRLine1) { $script:QRState.Ui.TxtQRLine1.Text = [string]$sel.QrLine1 }
            if ($null -ne $sel.QrLine2 -and $script:QRState.Ui.TxtQRLine2) { $script:QRState.Ui.TxtQRLine2.Text = [string]$sel.QrLine2 }
        } else {
            $script:QRState.Ui.CmbQRMode.SelectedIndex = 1
            for ($i = 0; $i -lt $script:QRState.Ui.CmbBCFormat.Items.Count; $i++) {
                if ($script:QRState.Ui.CmbBCFormat.Items[$i].Tag -eq $sel.Type) { $script:QRState.Ui.CmbBCFormat.SelectedIndex = $i; break }
            }
            if ($sel.BcStyle -and $script:QRState.Ui.CmbBCStyle) {
                for ($i = 0; $i -lt $script:QRState.Ui.CmbBCStyle.Items.Count; $i++) {
                    if ([string]$script:QRState.Ui.CmbBCStyle.Items[$i].Tag -eq $sel.BcStyle) { $script:QRState.Ui.CmbBCStyle.SelectedIndex = $i; break }
                }
            }
            if ($null -ne $sel.BatchLabel -and $script:QRState.Ui.TxtBCBatchLabel) { $script:QRState.Ui.TxtBCBatchLabel.Text = [string]$sel.BatchLabel }
            if ($sel.ScalePct -and $script:QRState.Ui.CmbBCScale) {
                for ($i = 0; $i -lt $script:QRState.Ui.CmbBCScale.Items.Count; $i++) {
                    if ([int]$script:QRState.Ui.CmbBCScale.Items[$i].Tag -eq [int]$sel.ScalePct) { $script:QRState.Ui.CmbBCScale.SelectedIndex = $i; break }
                }
            }
            if ($sel.HeightMode -and $script:QRState.Ui.CmbBCHeight) {
                for ($i = 0; $i -lt $script:QRState.Ui.CmbBCHeight.Items.Count; $i++) {
                    if ([string]$script:QRState.Ui.CmbBCHeight.Items[$i].Tag -eq $sel.HeightMode) { $script:QRState.Ui.CmbBCHeight.SelectedIndex = $i; break }
                }
            }
        }
        Update-QrTemplateFields -FillSampleIfSwitching $false
        $script:QRState.Ui.TxtQRMain.Text = $sel.Payload
        if ($script:QRState.Ui.TxtQRCaption) { $script:QRState.Ui.TxtQRCaption.Text = $sel.Caption }
        if ($sel.Fg) { $script:QRState.Ui.TxtQRFg.Text = $sel.Fg }
        if ($sel.Bg) { $script:QRState.Ui.TxtQRBg.Text = $sel.Bg }
        if ($sel.Accent -and $script:QRState.Ui.TxtQRAccent) { $script:QRState.Ui.TxtQRAccent.Text = $sel.Accent }
        if ($null -ne $sel.Transparent -and $script:QRState.Ui.ChkQRTransparent) { $script:QRState.Ui.ChkQRTransparent.IsChecked = [bool]$sel.Transparent }
        Invoke-NillyGenerateCode
    })

    Update-QrTemplateFields -FillSampleIfSwitching $false
    $UiMap.TxtQRMain.Text = "https://nillygraphics.com/"
    if ($UiMap.TxtQRCaption) { $UiMap.TxtQRCaption.Text = "" }
    Load-SavedClientCodes
    Invoke-NillyGenerateCode
}

Export-ModuleMember -Function Initialize-QrBarcodeTool, Invoke-NillyGenerateCode
