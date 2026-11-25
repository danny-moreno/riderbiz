package com.example.riderbiz.riderbiz_mobile;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.graphics.pdf.PdfDocument;
import android.graphics.pdf.PdfRenderer;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelFileDescriptor;
import android.provider.OpenableColumns;
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions;
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning;
import com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

/** Documents stay private to this app. Only the system save dialog writes outside. */
public final class ExpenseDocuments {
    private static final int SCAN = 7341, IMPORT = 7342, SAVE = 7343;
    private static final long MAX_PDF = 20L * 1024 * 1024, MAX_BUNDLE = 100L * 1024 * 1024;
    private final Activity activity;
    private final MethodChannel channel;
    private final ExecutorService io = Executors.newSingleThreadExecutor();
    private final Handler main = new Handler(Looper.getMainLooper());
    private MethodChannel.Result pending;
    private String saveId;
    private boolean disposed;

    public ExpenseDocuments(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        channel = new MethodChannel(messenger, "riderbiz/expense_documents");
        channel.setMethodCallHandler(this::call);
    }
    private interface Task { Object run() throws Exception; }
    private void work(MethodChannel.Result result, Task task) {
        io.execute(() -> {
            try {
                Object value = task.run();
                main.post(() -> { if (!disposed) result.success(value); });
            } catch (Exception error) {
                main.post(() -> { if (!disposed) result.error("document_error",
                    error.getMessage() == null ? "No se pudo procesar el PDF." : error.getMessage(), null); });
            }
        });
    }
    private void call(MethodCall call, MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "scanPdf":
                case "importPdf":
                    if (pending != null) { result.error("busy", "Ya hay un documento en curso.", null); return; }
                    pending = result;
                    if (call.method.equals("scanPdf")) {
                        GmsDocumentScannerOptions options = new GmsDocumentScannerOptions.Builder()
                            .setGalleryImportAllowed(true).setPageLimit(20)
                            .setResultFormats(GmsDocumentScannerOptions.RESULT_FORMAT_PDF)
                            .setScannerMode(GmsDocumentScannerOptions.SCANNER_MODE_FULL).build();
                        GmsDocumentScanning.getClient(options).getStartScanIntent(activity)
                            .addOnSuccessListener(sender -> {
                                if (disposed || pending == null) return;
                                try { activity.startIntentSenderForResult(sender, SCAN, null, 0, 0, 0); }
                                catch (Exception error) { failPending("No se pudo abrir el escáner."); }
                            }).addOnFailureListener(error -> failPending(
                                "No se pudo iniciar el escáner. Comprueba Google Play y la conexión para su primera descarga."));
                    } else {
                        activity.startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE).setType("application/pdf"), IMPORT);
                    }
                    return;
                case "renderPage":
                    work(result, () -> render(checked(call.arguments), number(args(call).get("index")))); return;
                case "verifyPdf": work(result, () -> { checked(call.arguments); return null; }); return;
                case "deleteDraft":
                    work(result, () -> { File f = file(text(args(call).get("fileId")));
                        if (!f.getName().startsWith("receipt-")) throw new IOException("Documento no válido.");
                        if (f.exists() && !f.delete()) throw new IOException("No se pudo retirar el borrador.");
                        return null; }); return;
                case "buildBundle": work(result, () -> bundle(args(call))); return;
                case "saveBundle":
                    if (pending != null) { result.error("busy", "Ya hay un documento en curso.", null); return; }
                    saveId = text(args(call).get("archiveId"));
                    if (!saveId.startsWith("archive-") || !file(saveId).isFile()) throw new IOException("Paquete no disponible.");
                    pending = result;
                    activity.startActivityForResult(new Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE).setType("application/zip")
                        .putExtra(Intent.EXTRA_TITLE, "RiderBiz_informe_justificantes.zip"), SAVE); return;
                case "deleteBundle":
                    work(result, () -> { String archive = text(args(call).get("archiveId"));
                        String report = text(args(call).get("reportId"));
                        if (archive.startsWith("archive-")) file(archive).delete();
                        if (report.startsWith("report-")) file(report).delete();
                        return null; }); return;
                default: result.notImplemented();
            }
        } catch (Exception error) {
            if (pending == result) { pending = null; saveId = null; }
            result.error("document_error", "No se pudo abrir el documento. Inténtalo de nuevo.", null);
        }
    }
    public boolean onActivityResult(int request, int code, Intent data) {
        if (request != SCAN && request != IMPORT && request != SAVE) return false;
        MethodChannel.Result result = pending; pending = null;
        String archive = saveId; saveId = null;
        if (result == null || disposed) return true;
        if (code != Activity.RESULT_OK || data == null) {
            result.success(request == SAVE ? false : null); return true;
        }
        if (request == SAVE) {
            Uri target = data.getData();
            work(result, () -> {
                if (target == null || archive == null) throw new IOException("No se eligió un destino.");
                try (InputStream input = new FileInputStream(file(archive));
                     OutputStream output = activity.getContentResolver().openOutputStream(target, "wt")) {
                    if (output == null) throw new IOException("No se pudo abrir el destino.");
                    copy(input, output, MAX_BUNDLE + MAX_PDF);
                }
                return true;
            }); return true;
        }
        final Uri uri;
        if (request == SCAN) {
            GmsDocumentScanningResult scan = GmsDocumentScanningResult.fromActivityResultIntent(data);
            uri = scan == null || scan.getPdf() == null ? null : scan.getPdf().getUri();
        } else uri = data.getData();
        work(result, () -> {
            if (uri == null) throw new IOException("El escaneo no devolvió un PDF.");
            File target = file("receipt-" + UUID.randomUUID() + ".pdf");
            try {
                try (InputStream input = activity.getContentResolver().openInputStream(uri);
                     OutputStream output = new FileOutputStream(target)) {
                    if (input == null) throw new IOException("No se pudo leer el PDF.");
                    copy(input, output, MAX_PDF);
                }
                Map<String, Object> metadata = describe(target, displayName(uri));
                if (number(metadata.get("pages")) > 20) throw new IOException("El justificante supera las 20 páginas.");
                return metadata;
            } catch (Exception error) { target.delete(); throw error; }
        }); return true;
    }
    private void failPending(String message) {
        MethodChannel.Result result = pending; pending = null;
        if (result != null && !disposed) result.error("scanner_unavailable", message, null);
    }
    private File file(String id) throws IOException {
        if (!id.matches("(receipt|report|archive)-[a-f0-9-]{36}\\.(pdf|zip)")) throw new IOException("Referencia no válida.");
        File root = new File(activity.getFilesDir(), "riderbiz_documents");
        if (!root.isDirectory() && !root.mkdirs()) throw new IOException("No se pudo preparar el almacenamiento.");
        File target = new File(root, id).getCanonicalFile();
        if (!target.getParentFile().equals(root.getCanonicalFile())) throw new IOException("Referencia no válida.");
        return target;
    }
    private File checked(Object value) throws Exception {
        Map<?, ?> data = (Map<?, ?>) value;
        File target = file(text(data.get("fileId")));
        if (!target.isFile() || !target.getName().endsWith(".pdf")) throw new IOException("No encuentro el PDF guardado.");
        if (!hash(target).equals(text(data.get("sha256")))) throw new IOException("El PDF ha cambiado. Revisa el justificante.");
        return target;
    }
    private Map<String, Object> describe(File target, String name) throws Exception {
        int pages;
        try (ParcelFileDescriptor fd = ParcelFileDescriptor.open(target, ParcelFileDescriptor.MODE_READ_ONLY);
             PdfRenderer pdf = new PdfRenderer(fd)) { pages = pdf.getPageCount(); }
        if (pages < 1 || pages > 200) throw new IOException("El PDF no tiene un número de páginas válido.");
        Map<String, Object> data = new HashMap<>();
        data.put("fileId", target.getName()); data.put("name", name);
        data.put("bytes", target.length()); data.put("pages", pages); data.put("sha256", hash(target));
        return data;
    }
    private byte[] render(File source, int index) throws Exception {
        try (ParcelFileDescriptor fd = ParcelFileDescriptor.open(source, ParcelFileDescriptor.MODE_READ_ONLY);
             PdfRenderer pdf = new PdfRenderer(fd)) {
            if (index < 0 || index >= pdf.getPageCount()) throw new IOException("Página no válida.");
            try (PdfRenderer.Page page = pdf.openPage(index)) {
                float scale = Math.min(1400f / page.getWidth(), 2000f / page.getHeight());
                Bitmap image = Bitmap.createBitmap(Math.max(1, Math.round(page.getWidth() * scale)),
                    Math.max(1, Math.round(page.getHeight() * scale)), Bitmap.Config.ARGB_8888);
                try {
                    image.eraseColor(Color.WHITE);
                    page.render(image, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);
                    ByteArrayOutputStream output = new ByteArrayOutputStream();
                    image.compress(Bitmap.CompressFormat.PNG, 100, output); return output.toByteArray();
                } finally { image.recycle(); }
            }
        }
    }
    private Object bundle(Map<?, ?> data) throws Exception {
        List<?> expenses = (List<?>) data.get("expenses");
        if (expenses == null || expenses.isEmpty() || expenses.size() > 1000) throw new IOException("Selecciona entre 1 y 1000 gastos.");
        List<File> documents = new ArrayList<>(); long total = 0;
        List<String> lines = new ArrayList<>();
        lines.add("RiderBiz · Informe y justificantes");
        lines.add("Cuenta: " + text(data.get("account"))); lines.add("Periodo: " + text(data.get("period")));
        Object overview = data.get("summary");
        if (overview instanceof List) for (Object line : (List<?>) overview) lines.add(text(line));
        lines.add("Gastos registrados: " + text(data.get("total"))); lines.add("");
        StringBuilder index = new StringBuilder("Referencia;Archivo;SHA-256\n");
        for (Object raw : expenses) {
            Map<?, ?> e = (Map<?, ?>) raw;
            String ref = text(e.get("reference"));
            if (!ref.matches("G[0-9]{3,4}")) throw new IOException("Referencia de gasto no válida.");
            lines.add(ref + " · " + text(e.get("date")) + " · " + text(e.get("category")) + " · " + text(e.get("amount")));
            if (!text(e.get("note")).isEmpty()) lines.add("Nota: " + text(e.get("note")));
            lines.add("Justificante: " + text(e.get("document"))); lines.add("");
            if (e.get("receipt") != null) {
                File document = checked(e.get("receipt")); total += document.length(); documents.add(document);
                if (total > MAX_BUNDLE) throw new IOException("Los justificantes superan 100 MB. Elige un periodo menor.");
                index.append(ref).append(';').append("justificantes/").append(ref).append(".pdf;").append(hash(document)).append('\n');
            } else documents.add(null);
        }
        File report = file("report-" + UUID.randomUUID() + ".pdf");
        File archive = file("archive-" + UUID.randomUUID() + ".zip");
        try {
            report(lines, report);
            try (ZipOutputStream zip = new ZipOutputStream(new FileOutputStream(archive))) {
                add(zip, "informe.pdf", report);
                add(zip, "gastos.csv", ("\uFEFF" + text(data.get("csv"))).getBytes(StandardCharsets.UTF_8));
                add(zip, "indice_justificantes.csv", ("\uFEFF" + index).getBytes(StandardCharsets.UTF_8));
                if (data.get("sourceCsv") instanceof String && !text(data.get("sourceCsv")).isEmpty())
                    add(zip, "informe_jornada.csv", text(data.get("sourceCsv")).getBytes(StandardCharsets.UTF_8));
                for (int i = 0; i < documents.size(); i++) if (documents.get(i) != null)
                    add(zip, "justificantes/" + text(((Map<?, ?>) expenses.get(i)).get("reference")) + ".pdf", documents.get(i));
            }
            Map<String, Object> result = new HashMap<>(); result.put("archiveId", archive.getName());
            result.put("report", describe(report, "Informe de gastos y justificantes.pdf")); return result;
        } catch (Exception error) { report.delete(); archive.delete(); throw error; }
    }
    private void report(List<String> content, File target) throws Exception {
        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG); paint.setTextSize(10);
        paint.setColor(Color.rgb(16, 45, 51));
        try { paint.setTypeface(Typeface.createFromAsset(activity.getAssets(), "flutter_assets/assets/fonts/Poppins-Regular.ttf")); }
        catch (RuntimeException ignored) { paint.setTypeface(Typeface.SANS_SERIF); }
        PdfDocument pdf = new PdfDocument();
        PdfDocument.Page page = null; int number = 0, y = 0;
        try {
            for (String source : content) {
                for (String paragraph : source.split("\\r\\n|\\r|\\n", -1)) {
                    String remaining = paragraph;
                    do {
                        if (page == null || y > 795) {
                            if (page != null) { pdf.finishPage(page); page = null; }
                            if (++number > 200) throw new IOException("El informe es demasiado largo.");
                            page = pdf.startPage(new PdfDocument.PageInfo.Builder(595, 842, number).create()); y = 40;
                            page.getCanvas().drawText("RiderBiz · " + number, 40, 820, paint);
                        }
                        int count = paint.breakText(remaining, true, 515, null);
                        if (count == 0 && !remaining.isEmpty()) count = 1;
                        page.getCanvas().drawText(remaining.substring(0, count), 40, y, paint); y += 16;
                        remaining = remaining.substring(count);
                    } while (!remaining.isEmpty());
                }
            }
            if (page != null) { pdf.finishPage(page); page = null; }
            try (OutputStream output = new FileOutputStream(target)) { pdf.writeTo(output); }
        } finally { if (page != null) pdf.finishPage(page); pdf.close(); }
    }
    private static void add(ZipOutputStream zip, String name, File source) throws IOException {
        zip.putNextEntry(new ZipEntry(name));
        try (InputStream input = new FileInputStream(source)) { copy(input, zip, MAX_PDF); }
        zip.closeEntry();
    }
    private static void add(ZipOutputStream zip, String name, byte[] data) throws IOException {
        zip.putNextEntry(new ZipEntry(name)); zip.write(data); zip.closeEntry();
    }
    private static void copy(InputStream input, OutputStream output, long limit) throws IOException {
        byte[] buffer = new byte[16384]; long total = 0; int read;
        while ((read = input.read(buffer)) != -1) {
            total += read;
            if (total > limit) throw new IOException("El PDF supera el tamaño permitido (20 MB por justificante).");
            output.write(buffer, 0, read);
        }
    }
    private static String hash(File source) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        try (InputStream input = new FileInputStream(source)) {
            byte[] bytes = new byte[16384]; int count;
            while ((count = input.read(bytes)) != -1) digest.update(bytes, 0, count);
        }
        StringBuilder result = new StringBuilder();
        for (byte value : digest.digest()) result.append(String.format(Locale.ROOT, "%02x", value & 255));
        return result.toString();
    }
    private String displayName(Uri uri) {
        try (android.database.Cursor cursor = activity.getContentResolver().query(uri, new String[]{OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (cursor != null && cursor.moveToFirst()) {
                String name = cursor.getString(0).replaceAll("[\\r\\n/\\\\]", "_");
                return name.length() > 100 ? name.substring(0, 100) : name;
            }
        } catch (RuntimeException ignored) { }
        return "Justificante.pdf";
    }
    private static String text(Object value) { return value == null ? "" : value.toString(); }
    private static int number(Object value) { return ((Number) value).intValue(); }
    private static Map<?, ?> args(MethodCall call) { return (Map<?, ?>) call.arguments; }
    public void dispose() {
        disposed = true; channel.setMethodCallHandler(null);
        if (pending != null) pending.error("closed", "La pantalla se cerró antes de terminar.", null);
        pending = null; io.shutdown();
    }
}
