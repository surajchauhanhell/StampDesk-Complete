import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';

import '../../features/shared/models/document_record.dart';
import '../../features/shared/models/stamp_asset.dart';

class FileService {
  FileService({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  Future<DocumentRecord?> pickDocument() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'docx', 'png', 'jpg', 'jpeg', 'webp', 'bmp', 'gif', 'tiff'],
    );
    final file = result?.files.first;
    if (file == null || file.path == null) return null;
    return importFile(file.path!);
  }

  Future<DocumentRecord?> pickPdf() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    final file = result?.files.first;
    if (file == null) return null;

    final bytes = await _platformFileBytes(file);
    if (bytes == null) {
      throw const FileSystemException('Unable to read selected PDF');
    }

    final id = _uuid.v4();
    final destination = await _documentFile(id, file.name);
    await destination.writeAsBytes(bytes, flush: true);
    final pageCount = _pdfPageCount(bytes);
    final now = DateTime.now();

    return DocumentRecord(
      id: id,
      name: p.basenameWithoutExtension(file.name),
      originalPath: file.path ?? destination.path,
      localPath: destination.path,
      sourceType: 'pdf',
      pageCount: pageCount,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<DocumentRecord?> pickDocx() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['docx'],
    );
    final file = result?.files.first;
    if (file == null) return null;

    final bytes = await _platformFileBytes(file);
    if (bytes == null) {
      throw const FileSystemException('Unable to read selected DOCX');
    }

    final id = _uuid.v4();
    final paragraphs = _extractDocxParagraphs(bytes);
    final pdfBytes = _docxTextToPdf(file.name, paragraphs);
    final destination = await _documentFile(id, '${p.basenameWithoutExtension(file.name)}.pdf');
    await destination.writeAsBytes(pdfBytes, flush: true);
    final original = await _originalFile(id, file.name);
    await original.writeAsBytes(bytes, flush: true);
    final now = DateTime.now();

    return DocumentRecord(
      id: id,
      name: p.basenameWithoutExtension(file.name),
      originalPath: original.path,
      localPath: destination.path,
      sourceType: 'docx',
      pageCount: _pdfPageCount(pdfBytes),
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<DocumentRecord?> pickImage() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg'],
    );
    final file = result?.files.first;
    if (file == null) return null;

    final bytes = await _platformFileBytes(file);
    if (bytes == null) {
      throw const FileSystemException('Unable to read selected image');
    }

    final id = _uuid.v4();
    final pdfBytes = _imageToPdf(file.name, bytes);
    final destination = await _documentFile(id, '${p.basenameWithoutExtension(file.name)}.pdf');
    await destination.writeAsBytes(pdfBytes, flush: true);
    final original = await _originalFile(id, file.name);
    await original.writeAsBytes(bytes, flush: true);
    final now = DateTime.now();

    return DocumentRecord(
      id: id,
      name: p.basenameWithoutExtension(file.name),
      originalPath: original.path,
      localPath: destination.path,
      sourceType: 'image',
      pageCount: 1,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<DocumentRecord?> importFile(String path) async {
    final file = File(path);
    if (!file.existsSync()) return null;

    final bytes = await file.readAsBytes();
    final name = p.basename(path);
    final ext = p.extension(path).toLowerCase();

    final id = _uuid.v4();
    final now = DateTime.now();

    if (ext == '.pdf') {
      final destination = await _documentFile(id, name);
      await destination.writeAsBytes(bytes, flush: true);
      return DocumentRecord(
        id: id,
        name: p.basenameWithoutExtension(name),
        originalPath: path,
        localPath: destination.path,
        sourceType: 'pdf',
        pageCount: _pdfPageCount(bytes),
        createdAt: now,
        updatedAt: now,
      );
    } else if (ext == '.docx') {
      final paragraphs = _extractDocxParagraphs(bytes);
      final pdfBytes = _docxTextToPdf(name, paragraphs);
      final destination = await _documentFile(id, '${p.basenameWithoutExtension(name)}.pdf');
      await destination.writeAsBytes(pdfBytes, flush: true);
      final original = await _originalFile(id, name);
      await original.writeAsBytes(bytes, flush: true);
      return DocumentRecord(
        id: id,
        name: p.basenameWithoutExtension(name),
        originalPath: original.path,
        localPath: destination.path,
        sourceType: 'docx',
        pageCount: _pdfPageCount(pdfBytes),
        createdAt: now,
        updatedAt: now,
      );
    } else if (['.png', '.jpg', '.jpeg', '.webp', '.bmp', '.gif', '.tiff'].contains(ext)) {
      final pdfBytes = _imageToPdf(name, bytes);
      final destination = await _documentFile(id, '${p.basenameWithoutExtension(name)}.pdf');
      await destination.writeAsBytes(pdfBytes, flush: true);
      final original = await _originalFile(id, name);
      await original.writeAsBytes(bytes, flush: true);
      return DocumentRecord(
        id: id,
        name: p.basenameWithoutExtension(name),
        originalPath: original.path,
        localPath: destination.path,
        sourceType: 'image',
        pageCount: 1,
        createdAt: now,
        updatedAt: now,
      );
    }
    return null;
  }

  Future<StampAsset?> pickStampImage({required String category}) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg'],
    );
    final file = result?.files.first;
    if (file == null) return null;

    final bytes = await _platformFileBytes(file);
    if (bytes == null) {
      throw const FileSystemException('Unable to read selected stamp image');
    }

    final id = _uuid.v4();
    final destination = await _stampFile(id, file.name);
    await destination.writeAsBytes(bytes, flush: true);

    return StampAsset(
      id: id,
      name: p.basenameWithoutExtension(file.name),
      category: category,
      filePath: destination.path,
      createdAt: DateTime.now(),
    );
  }

  Future<StampAsset> saveSignature(Uint8List pngBytes, {String name = 'Signature'}) async {
    final id = _uuid.v4();
    final destination = await _stampFile(id, '$name.png');
    await destination.writeAsBytes(pngBytes, flush: true);
    return StampAsset(
      id: id,
      name: name,
      category: 'Custom',
      filePath: destination.path,
      createdAt: DateTime.now(),
    );
  }

  Future<DocumentRecord> duplicateDocument(DocumentRecord source) async {
    final id = _uuid.v4();
    final destination = await _documentFile(id, '${source.name} copy.pdf');
    await File(source.localPath).copy(destination.path);
    final now = DateTime.now();
    return source.copyWith(
      id: id,
      name: '${source.name} copy',
      localPath: destination.path,
      originalPath: source.originalPath,
      createdAt: now,
      updatedAt: now,
      clearExportedPath: true,
      isFavorite: false,
    );
  }

  Future<File?> exportFile(String name, {String? defaultExt, List<String>? allowedExtensions}) async {
    if (Platform.isIOS || Platform.isAndroid) {
      final directory = await getTemporaryDirectory();
      return File(p.join(directory.path, _safeFileName(name)));
    }
    final downloads = await getDownloadsDirectory();
    final directory = downloads ?? await _ensureSubdirectory('exports');
    
    final path = await FilePicker.saveFile(
      dialogTitle: 'Export Stamped Document',
      fileName: _safeFileName(name),
      initialDirectory: directory.path,
      type: FileType.custom,
      allowedExtensions: allowedExtensions ?? ['pdf'],
      bytes: Uint8List(0),
    );
    
    if (path == null) return null;
    return File(path);
  }

  Future<Directory?> downloadsDirectory() async {
    return getDownloadsDirectory();
  }

  Future<Uint8List?> _platformFileBytes(PlatformFile file) async {
    if (file.bytes != null) return file.bytes!;
    if (file.path == null) return null;
    return await File(file.path!).readAsBytes();
  }

  Future<File> _documentFile(String id, String name) async {
    final directory = await _ensureSubdirectory('documents');
    return File(p.join(directory.path, '${id}_${_safeFileName(name)}'));
  }

  Future<File> _originalFile(String id, String name) async {
    final directory = await _ensureSubdirectory('originals');
    return File(p.join(directory.path, '${id}_${_safeFileName(name)}'));
  }

  Future<File> _stampFile(String id, String name) async {
    final directory = await _ensureSubdirectory('stamps');
    return File(p.join(directory.path, '${id}_${_safeFileName(name)}'));
  }

  Future<Directory> _ensureSubdirectory(String name) async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(p.join(root.path, 'StampDesk', name));
    if (!directory.existsSync()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  String _safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim();
    return cleaned.isEmpty ? 'stampdesk-file' : cleaned;
  }

  int _pdfPageCount(List<int> bytes) {
    final document = PdfDocument(inputBytes: bytes);
    final count = document.pages.count;
    document.dispose();
    return count;
  }

  List<String> _extractDocxParagraphs(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final documentFile = archive.findFile('word/document.xml');
    if (documentFile == null) {
      throw const FormatException('DOCX is missing word/document.xml');
    }

    final xml = XmlDocument.parse(utf8.decode(documentFile.content));
    final paragraphs = <String>[];
    for (final paragraph in xml.findAllElements('w:p')) {
      final text = paragraph
          .findAllElements('w:t')
          .map((node) => node.innerText)
          .join()
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (text.isNotEmpty) paragraphs.add(text);
    }
    return paragraphs.isEmpty ? ['Empty DOCX document'] : paragraphs;
  }

  List<int> _docxTextToPdf(String title, List<String> paragraphs) {
    final document = PdfDocument();
    document.documentInformation.title = p.basenameWithoutExtension(title);
    document.pageSettings.margins.all = 44;
    final titleFont = PdfStandardFont(PdfFontFamily.helvetica, 18, style: PdfFontStyle.bold);
    final bodyFont = PdfStandardFont(PdfFontFamily.helvetica, 11);
    final mutedBrush = PdfSolidBrush(PdfColor(89, 99, 120));
    final textBrush = PdfSolidBrush(PdfColor(29, 39, 57));

    var page = document.pages.add();
    var pageSize = page.getClientSize();
    var y = 0.0;
    page.graphics.drawString(
      p.basenameWithoutExtension(title),
      titleFont,
      brush: textBrush,
      bounds: Rect.fromLTWH(0, y, pageSize.width, 26),
    );
    y += 34;
    page.graphics.drawString(
      'Converted locally from DOCX for stamping in StampDesk.',
      bodyFont,
      brush: mutedBrush,
      bounds: Rect.fromLTWH(0, y, pageSize.width, 18),
    );
    y += 28;

    for (final paragraph in paragraphs) {
      for (final line in _wrap(paragraph, 92)) {
        if (y > pageSize.height - 28) {
          page = document.pages.add();
          pageSize = page.getClientSize();
          y = 0;
        }
        page.graphics.drawString(
          line,
          bodyFont,
          brush: textBrush,
          bounds: Rect.fromLTWH(0, y, pageSize.width, 18),
        );
        y += 16;
      }
      y += 8;
    }

    final bytes = document.saveSync();
    document.dispose();
    return bytes;
  }

  List<int> _imageToPdf(String title, Uint8List imageBytes) {
    final document = PdfDocument();
    document.documentInformation.title = p.basenameWithoutExtension(title);
    final image = PdfBitmap(imageBytes);
    
    final page = document.pages.add();
    final pageSize = page.getClientSize();
    
    final double imageWidth = image.width.toDouble();
    final double imageHeight = image.height.toDouble();
    double drawWidth = pageSize.width;
    double drawHeight = (imageHeight / imageWidth) * drawWidth;
    
    if (drawHeight > pageSize.height) {
      drawHeight = pageSize.height;
      drawWidth = (imageWidth / imageHeight) * drawHeight;
    }
    
    page.graphics.drawImage(
      image,
      Rect.fromLTWH(
        (pageSize.width - drawWidth) / 2,
        (pageSize.height - drawHeight) / 2,
        drawWidth,
        drawHeight,
      ),
    );
    
    final bytes = document.saveSync();
    document.dispose();
    return bytes;
  }

  List<String> _wrap(String text, int maxChars) {
    final words = text.split(' ');
    final lines = <String>[];
    var current = StringBuffer();
    for (final word in words) {
      if (current.isEmpty) {
        current.write(word);
        continue;
      }
      if (current.length + word.length + 1 > maxChars) {
        lines.add(current.toString());
        current = StringBuffer(word);
      } else {
        current.write(' $word');
      }
    }
    if (current.isNotEmpty) lines.add(current.toString());
    return lines;
  }
}
