package com.example.riderbiz.riderbiz_mobile;

import com.google.zxing.BarcodeFormat;
import com.google.zxing.BinaryBitmap;
import com.google.zxing.DecodeHintType;
import com.google.zxing.MultiFormatReader;
import com.google.zxing.PlanarYUVLuminanceSource;
import com.google.zxing.ReaderException;
import com.google.zxing.Result;
import com.google.zxing.ResultPoint;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.datamatrix.DataMatrixReader;
import com.google.zxing.datamatrix.detector.Detector;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;
import java.util.Arrays;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.Map;
import java.util.regex.Pattern;

final class LabelLayoutChannel {
    private static final Pattern REFERENCE = Pattern.compile("ES[0-9]{10}");

    private static final Pattern DHL_PIECE = Pattern.compile("JVGL[0-9]{20}");

    static void register(BinaryMessenger messenger) {
        MethodChannel channel = new MethodChannel(messenger, "riderbiz/label-layout",
                io.flutter.plugin.common.StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue());
        channel.setMethodCallHandler((call, reply) -> {
            boolean dhl = "readDhlPiece".equals(call.method);
            if (!dhl && !"locateMatrix".equals(call.method)) {
                reply.notImplemented();
                return;
            }
            byte[] pixels = call.argument("pixels");
            Integer w = call.argument("width"), h = call.argument("height");
            if (w == null || h == null || pixels == null || w < 12 || h < 12 ||
                    w > 640 || h > 640 || pixels.length != w*h) {
                reply.error("geometry", "Recorte no válido", null);
                return;
            }
            try {
                if (dhl) {
                    reply.success(readDhlPiece(pixels, w, h));
                } else {
                    reply.success(read(pixels, w, h));
                }
            } finally {
                Arrays.fill(pixels, (byte) 0);
            }
        });
    }

    private static BinaryBitmap bitmap(byte[] plane, int w, int h) {
        return new BinaryBitmap(new HybridBinarizer(
            new PlanarYUVLuminanceSource(plane, w, h, 0, 0, w, h, false)));
    }

    private static String dhlValue(byte[] pixels, int w, int h) {
        try {
            String value = new DataMatrixReader().decode(bitmap(pixels, w, h)).getText();
            return value != null && DHL_PIECE.matcher(value).matches() ? value : null;
        } catch (ReaderException unreadable) {
            return null;
        }
    }

    private static String readDhlPiece(byte[] pixels, int w, int h) {
        String value = dhlValue(pixels, w, h);
        if (value != null || Math.min(w, h) < 80) return value;
        byte[] half = halfPlane(pixels, w, h);
        try {
            return dhlValue(half, w/2, h/2);
        } finally {
            Arrays.fill(half, (byte)0);
        }
    }

    private static byte[] halfPlane(byte[] pixels, int w, int h) {
        int sw = w/2, sh = h/2;
        byte[] half = new byte[sw*sh];
        for (int y = 0; y < sh; y++) {
            for (int x = 0; x < sw; x++) {
                int pos = 2*y*w + 2*x;
                half[y*sw+x] = (byte)(((pixels[pos]&255) + (pixels[pos+1]&255) +
                        (pixels[pos+w]&255) + (pixels[pos+w+1]&255) + 2)/4);
            }
        }
        return half;
    }

    private static Map<String, Object> read(byte[] pixels, int w, int h) {
        BinaryBitmap raw = bitmap(pixels, w, h);
        DataMatrixReader reader = new DataMatrixReader();
        try {
            return result(reader.decode(raw));
        } catch (ReaderException faintPrint) {
            // Retry once on the same crop. Two separable passes smooth thermal-print gaps.
        }
        int radius = Math.min(w, h) >= 140 ? 2 : 1;
        byte[] tmp = new byte[pixels.length], filtered = new byte[pixels.length];
        try {
            smooth(pixels, tmp, w, h, 1, w, radius);
            smooth(tmp, filtered, h, w, w, 1, radius);
            try {
                return result(reader.decode(bitmap(filtered, w, h)));
            } catch (ReaderException unreadable) {
                // Preserve the other previously supported label markers.
            }
            // The recording contains dotted modules that merge at half resolution.
            if (Math.min(w, h) >= 80) {
                int sw = w/2, sh = h/2;
                byte[] half = halfPlane(pixels, w, h);
                try {
                    Result small = reader.decode(bitmap(half, sw, sh));
                    ResultPoint[] points = small.getResultPoints();
                    if (points != null) {
                        ResultPoint[] scaled = new ResultPoint[points.length];
                        for (int n = 0; n < points.length; n++) {
                            if (points[n] != null) scaled[n] = new ResultPoint(2*points[n].getX(), 2*points[n].getY());
                        }
                        return bounds(scaled, suffixOf(small), true);
                    }
                } catch (ReaderException ignored) {
                    // Continue with the other markers supported by the layout.
                } finally {
                    Arrays.fill(half, (byte)0);
                }
            }
            Map<DecodeHintType, Object> hints = new EnumMap<>(DecodeHintType.class);
            hints.put(DecodeHintType.POSSIBLE_FORMATS, Arrays.asList(BarcodeFormat.QR_CODE, BarcodeFormat.AZTEC));
            try {
                return result(new MultiFormatReader().decode(raw, hints));
            } catch (ReaderException otherFormatsAbsent) {
                // A damaged matrix may still have a measurable finder pattern.
            }
            try {
                return bounds(new Detector(raw.getBlackMatrix()).detect().getPoints(), null, false);
            } catch (ReaderException missing) {
                return null;
            }
        } finally {
            Arrays.fill(tmp, (byte) 0);
            Arrays.fill(filtered, (byte) 0);
        }
    }

    private static void smooth(byte[] src, byte[] dst, int width, int rows,
                               int step, int rowStep, int radius) {
        int span = 2 * radius + 1;
        for (int y = 0; y < rows; y++) {
            int base = y * rowStep, sum = 0;
            for (int k = -radius; k <= radius; k++) {
                sum += src[base + Math.max(k, 0) * step] & 255;
            }
            for (int x = 0; x < width; x++) {
                dst[base + x * step] = (byte) ((sum + radius) / span);
                sum += (src[base + Math.min(width-1, x+radius+1) * step] & 255)
                     - (src[base + Math.max(0, x-radius) * step] & 255);
            }
        }
    }

    private static Map<String, Object> result(Result result) {
        return bounds(result.getResultPoints(), suffixOf(result), true);
    }

    private static String suffixOf(Result result) {
        String value = result.getText();
        return result.getBarcodeFormat() == BarcodeFormat.DATA_MATRIX && value != null
                && REFERENCE.matcher(value).matches() ? value.substring(value.length()-4) : null;
    }

    private static Map<String, Object> bounds(ResultPoint[] points, String suffix, boolean decoded) {
        if (points == null || points.length < 3) return null;
        double x0=Double.MAX_VALUE, y0=Double.MAX_VALUE, x1=0, y1=0;
        for (ResultPoint point : points) {
            if (point == null) continue;
            x0=Math.min(x0,point.getX()); x1=Math.max(x1,point.getX());
            y0=Math.min(y0,point.getY()); y1=Math.max(y1,point.getY());
        }
        if (x1 <= x0 || y1 <= y0) return null;
        Map<String, Object> values = new HashMap<>();
        values.put("bounds", Arrays.asList(x0,y0,x1,y1));
        values.put("decoded", decoded);
        if (suffix != null) values.put("suffix", suffix);
        return values;
    }
}
