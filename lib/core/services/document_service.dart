import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:collection/collection.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:xml/xml.dart';

import '../utils/formatters.dart';

class DocumentException implements Exception {
  DocumentException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Local document creation/conversion helpers built on the pure-Dart `pdf`
/// package and direct OOXML (ZIP + XML) generation. Office round-trips keep
/// text content and basic layout; exact visual fidelity of fonts/shapes is not
/// preserved (see `docs/KNOWN_LIMITATIONS.md`).
class DocumentService {
  pw.Font? _regular;
  pw.Font? _bold;

  pw.Font? get regularFont => _regular;
  pw.Font? get boldFont => _bold;

  Future<void> loadFonts() async {
    if (_regular != null && _bold != null) return;
    final reg = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/Inter-Bold.ttf');
    _regular = pw.Font.ttf(reg);
    _bold = pw.Font.ttf(bold);
  }

  pw.TextStyle _style({
    double size = 11,
    bool bold = false,
    PdfColor? color,
    double? lineSpacing,
  }) => pw.TextStyle(
    font: bold ? _bold : _regular,
    fontSize: size,
    color: color,
    lineSpacing: lineSpacing,
  );

  // ---------------------------------------------------------------------------
  // Text / template PDF creation
  // ---------------------------------------------------------------------------

  Future<Uint8List> textToPdf({
    required String title,
    required String content,
    bool landscape = false,
  }) async {
    await loadFonts();
    final doc = pw.Document(title: title.isEmpty ? 'Document' : title);
    final base = landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    final paragraphs = content
        .replaceAll('\r\n', '\n')
        .split('\n')
        .map((e) => e.trimRight())
        .toList();
    doc.addPage(
      pw.MultiPage(
        pageFormat: base,
        margin: const pw.EdgeInsets.fromLTRB(48, 52, 48, 52),
        header: title.trim().isEmpty
            ? null
            : (ctx) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 16),
                child: pw.Text(title, style: _style(size: 18, bold: true)),
              ),
        build: (ctx) => paragraphs.isEmpty
            ? [pw.Text('', style: _style())]
            : paragraphs
                  .map(
                    (p) => pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 6),
                      child: pw.Text(
                        p.isEmpty ? ' ' : p,
                        style: _style(size: 11, lineSpacing: 2.5),
                      ),
                    ),
                  )
                  .toList(),
      ),
    );
    return doc.save();
  }

  Future<Uint8List> createTemplatePdf({
    required String pageSize,
    required bool landscape,
    required int pages,
    required String pattern,
    required String pageColorHex,
  }) async {
    await loadFonts();
    final format = switch (pageSize) {
      'Letter' => PdfPageFormat.letter,
      'Legal' => PdfPageFormat.legal,
      _ => PdfPageFormat.a4,
    };
    final pageFormat = landscape ? format.landscape : format.portrait;
    final bg = PdfColor.fromInt(parseHexColor(pageColorHex).toARGB32());
    final lightPaper = parseHexColor(pageColorHex).computeLuminance() > 0.6;
    final doc = pw.Document(title: 'Created document');
    final count = pages.clamp(1, 100);
    final theme = pw.PageTheme(
      pageFormat: pageFormat,
      margin: const pw.EdgeInsets.all(32),
      buildBackground: (ctx) =>
          pw.FullPage(ignoreMargins: true, child: pw.Container(color: bg)),
    );
    final width = pageFormat.width - 64;
    final height = pageFormat.height - 64;
    for (var i = 0; i < count; i++) {
      doc.addPage(
        pw.Page(
          pageTheme: theme,
          build: (ctx) => pattern == 'Blank'
              ? pw.SizedBox.expand()
              : pw.CustomPaint(
                  size: PdfPoint(width, height),
                  painter: (canvas, size) {
                    final lineColor = lightPaper
                        ? PdfColors.grey400
                        : PdfColors.grey600;
                    canvas
                      ..setStrokeColor(lineColor)
                      ..setLineWidth(0.6);
                    if (pattern == 'Lined') {
                      const gap = 28.0;
                      for (var y = gap; y < size.y; y += gap) {
                        canvas
                          ..moveTo(0, y)
                          ..lineTo(size.x, y)
                          ..strokePath();
                      }
                    } else if (pattern == 'Grid') {
                      const gap = 24.0;
                      for (var y = gap; y < size.y; y += gap) {
                        canvas
                          ..moveTo(0, y)
                          ..lineTo(size.x, y)
                          ..strokePath();
                      }
                      for (var x = gap; x < size.x; x += gap) {
                        canvas
                          ..moveTo(x, 0)
                          ..lineTo(x, size.y)
                          ..strokePath();
                      }
                    } else if (pattern == 'Dotted') {
                      const gap = 24.0;
                      canvas.setFillColor(lineColor);
                      for (var y = gap; y < size.y; y += gap) {
                        for (var x = gap; x < size.x; x += gap) {
                          canvas.drawEllipse(x, y, 1.1, 1.1);
                          canvas.fillPath();
                        }
                      }
                    }
                  },
                ),
        ),
      );
    }
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Images to PDF
  // ---------------------------------------------------------------------------

  Future<Uint8List> imagesToPdf(
    List<String> imagePaths, {
    String pageSize = 'A4',
    bool landscape = false,
    String margin = 'Small',
  }) async {
    if (imagePaths.isEmpty) {
      throw DocumentException('Select at least one image.');
    }
    final doc = pw.Document();
    final marginPoints = switch (margin) {
      'None' => 0.0,
      'Big' => 36.0,
      _ => 18.0,
    };
    for (final path in imagePaths) {
      final file = File(path);
      if (!file.existsSync())
        throw DocumentException(
          'Image not found: ${file.uri.pathSegments.last}',
        );
      final bytes = await _normalizeImageForPdf(await file.readAsBytes());
      final memory = pw.MemoryImage(bytes);
      if (pageSize == 'Fit to image') {
        final decoded = img.decodeImage(bytes);
        final w = (decoded?.width ?? 800).toDouble().clamp(100, 1400);
        final h = (decoded?.height ?? 1000).toDouble().clamp(100, 1400);
        final format = PdfPageFormat(
          w + marginPoints * 2,
          h + marginPoints * 2,
        );
        doc.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.all(marginPoints),
            build: (ctx) =>
                pw.Center(child: pw.Image(memory, fit: pw.BoxFit.contain)),
          ),
        );
      } else {
        final base = switch (pageSize) {
          'Letter' => PdfPageFormat.letter,
          'Legal' => PdfPageFormat.legal,
          _ => PdfPageFormat.a4,
        };
        final format = landscape ? base.landscape : base.portrait;
        doc.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.all(marginPoints),
            build: (ctx) =>
                pw.Center(child: pw.Image(memory, fit: pw.BoxFit.contain)),
          ),
        );
      }
    }
    return doc.save();
  }

  Future<Uint8List> _normalizeImageForPdf(Uint8List bytes) async {
    final ext = _sniffImage(bytes);
    if (ext == 'jpg' || ext == 'png') return bytes;
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw DocumentException('Unsupported image format.');
    return Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
  }

  String _sniffImage(Uint8List b) {
    if (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8) return 'jpg';
    if (b.length > 8 &&
        b[0] == 0x89 &&
        b[1] == 0x50 &&
        b[2] == 0x4E &&
        b[3] == 0x47) {
      return 'png';
    }
    if (b.length > 3 && b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46)
      return 'gif';
    return 'other';
  }

  // ---------------------------------------------------------------------------
  // Office -> PDF
  // ---------------------------------------------------------------------------

  Future<Uint8List> docxToPdf(String path) async {
    await loadFonts();
    final paragraphs = extractDocxParagraphs(await _readBytes(path));
    final bodyText = paragraphs.where((p) => p.trim().isNotEmpty).toList();
    if (bodyText.isEmpty) {
      throw DocumentException('The DOCX document contains no readable text.');
    }
    final doc = pw.Document(title: fileBaseName(path));
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(56, 56, 56, 56),
        build: (ctx) => bodyText
            .map(
              (p) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text(p, style: _style(size: 11.5, lineSpacing: 3)),
              ),
            )
            .toList(),
      ),
    );
    return doc.save();
  }

  Future<Uint8List> pptxToPdf(String path) async {
    await loadFonts();
    final slides = extractPptxSlides(await _readBytes(path));
    if (slides.isEmpty) {
      throw DocumentException(
        'The PPTX presentation contains no readable text.',
      );
    }
    final doc = pw.Document(title: fileBaseName(path));
    for (var i = 0; i < slides.length; i++) {
      final lines = slides[i].where((l) => l.trim().isNotEmpty).toList();
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(48),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Slide ${i + 1}',
                style: _style(size: 9, color: PdfColors.grey600),
              ),
              pw.SizedBox(height: 12),
              ...lines.map(
                (line) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 8),
                  child: pw.Text(line, style: _style(size: 16, lineSpacing: 4)),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return doc.save();
  }

  Future<Uint8List> xlsxToPdf(String path) async {
    await loadFonts();
    final sheets = extractXlsxSheets(await _readBytes(path));
    if (sheets.isEmpty) {
      throw DocumentException('The XLSX workbook contains no readable cells.');
    }
    final doc = pw.Document(title: fileBaseName(path));
    var added = 0;
    for (final sheet in sheets) {
      final rows = sheet.rows
          .where((r) => r.any((c) => c.trim().isNotEmpty))
          .toList();
      if (rows.isEmpty) continue;
      final lines = rows.map((r) {
        final maxCols = r.length > 8 ? 8 : r.length;
        return r
            .take(maxCols)
            .map((c) => c.replaceAll('\n', ' '))
            .join('  |  ');
      }).toList();
      added++;
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.fromLTRB(36, 40, 36, 40),
          header: (ctx) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Text(sheet.name, style: _style(size: 14, bold: true)),
          ),
          build: (ctx) => lines
              .map(
                (line) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 4),
                  child: pw.Text(
                    line,
                    style: _style(size: 9.5, lineSpacing: 2),
                  ),
                ),
              )
              .toList(),
        ),
      );
    }
    if (added == 0) {
      throw DocumentException('The XLSX workbook contains no readable cells.');
    }
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // PDF -> Office (text based, locally generated OOXML)
  // ---------------------------------------------------------------------------

  Uint8List textToDocx(List<String> pages) {
    final paragraphs = <String>[];
    for (var i = 0; i < pages.length; i++) {
      final lines = pages[i].replaceAll('\r\n', '\n').split('\n');
      for (final line in lines) {
        paragraphs.add(line.trimRight());
      }
      if (i < pages.length - 1) paragraphs.add('');
    }
    final body = paragraphs
        .map(
          (p) =>
              '<w:p><w:r><w:t xml:space="preserve">${_xmlEscape(p)}</w:t></w:r></w:p>',
        )
        .join();
    final documentXml =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:body>$body'
        '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr>'
        '</w:body></w:document>';
    return _zip({
      '[Content_Types].xml':
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
          '</Types>',
      '_rels/.rels':
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
          '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
          '</Relationships>',
      'word/document.xml': documentXml,
    });
  }

  Uint8List textToXlsx(List<String> pages) {
    final sheetCount = pages.isEmpty ? 1 : pages.length;
    final sheetsXml = <String>[];
    for (var s = 0; s < sheetCount; s++) {
      final rows = <String>[];
      final lines = s < pages.length ? pages[s].split('\n') : <String>[];
      for (var r = 0; r < lines.length; r++) {
        final line = lines[r].replaceAll('\r', '');
        if (line.trim().isEmpty) continue;
        final cells = line.split(RegExp(r'\s{2,}|\t'));
        final rowNumber = rows.length + 1;
        final cellsXml = <String>[];
        for (var c = 0; c < cells.length; c++) {
          if (cells[c].trim().isEmpty) continue;
          final col = _columnName(c);
          cellsXml.add(
            '<c r="$col$rowNumber" t="inlineStr"><is><t xml:space="preserve">${_xmlEscape(cells[c].trim())}</t></is></c>',
          );
        }
        rows.add('<row r="$rowNumber">${cellsXml.join()}</row>');
      }
      sheetsXml.add(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<cols><col min="1" max="8" width="28" customWidth="1"/></cols>'
        '<sheetData>${rows.join()}</sheetData></worksheet>',
      );
    }
    final contentOverrides = List.generate(
      sheetCount,
      (i) =>
          '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
    ).join();
    final sheets = List.generate(
      sheetCount,
      (i) =>
          '<sheet name="${_xmlEscape('Page ${i + 1}')}" sheetId="${i + 1}" r:id="rId${i + 1}"/>',
    ).join();
    final rels = List.generate(
      sheetCount,
      (i) =>
          '<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>',
    ).join();
    final files = <String, String>{
      '[Content_Types].xml':
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
          '$contentOverrides</Types>',
      '_rels/.rels':
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
          '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
          '</Relationships>',
      'xl/workbook.xml':
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
          '<sheets>$sheets</sheets></workbook>',
      'xl/_rels/workbook.xml.rels':
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">$rels</Relationships>',
    };
    for (var i = 0; i < sheetCount; i++) {
      files['xl/worksheets/sheet${i + 1}.xml'] = sheetsXml[i];
    }
    return _zip(files);
  }

  /// Builds a minimal but standards-conformant PPTX presentation with one text
  /// slide per group of ~12 lines.
  Uint8List textToPptx(List<String> pages, {String title = 'Presentation'}) {
    final slideTexts = <List<String>>[];
    for (final page in pages) {
      final lines = page
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.isEmpty) {
        slideTexts.add(['']);
        continue;
      }
      for (var i = 0; i < lines.length; i += 12) {
        slideTexts.add(
          lines.sublist(i, i + 12 > lines.length ? lines.length : i + 12),
        );
      }
    }
    if (slideTexts.isEmpty) slideTexts.add(['']);
    const nsA = 'http://schemas.openxmlformats.org/drawingml/2006/main';
    const nsR =
        'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
    const nsP = 'http://schemas.openxmlformats.org/presentationml/2006/main';
    final files = <String, String>{};

    final slideOverrides = List.generate(
      slideTexts.length,
      (i) =>
          '<Override PartName="/ppt/slides/slide${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>',
    ).join();
    files['[Content_Types].xml'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>'
        '<Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>'
        '<Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>'
        '<Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>'
        '$slideOverrides</Types>';
    files['_rels/.rels'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>'
        '</Relationships>';
    final slideIds = List.generate(
      slideTexts.length,
      (i) => '<p:sldId id="${256 + i}" r:id="rId${i + 2}"/>',
    ).join();
    files['ppt/presentation.xml'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<p:presentation xmlns:a="$nsA" xmlns:r="$nsR" xmlns:p="$nsP">'
        '<p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>'
        '<p:sldIdLst>$slideIds</p:sldIdLst>'
        '<p:sldSz cx="9144000" cy="6858000"/><p:notesSz cx="6858000" cy="9144000"/>'
        '</p:presentation>';
    final presRels = [
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>',
      ...List.generate(
        slideTexts.length,
        (i) =>
            '<Relationship Id="rId${i + 2}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide${i + 1}.xml"/>',
      ),
    ].join();
    files['ppt/_rels/presentation.xml.rels'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">$presRels</Relationships>';
    const emptyTree =
        '<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
        '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>';
    files['ppt/slideMasters/slideMaster1.xml'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<p:sldMaster xmlns:a="$nsA" xmlns:r="$nsR" xmlns:p="$nsP">'
        '<p:cSld><p:spTree>$emptyTree</p:spTree></p:cSld>'
        '<p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>'
        '<p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>'
        '</p:sldMaster>';
    files['ppt/slideMasters/_rels/slideMaster1.xml.rels'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/>'
        '</Relationships>';
    files['ppt/slideLayouts/slideLayout1.xml'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<p:sldLayout xmlns:a="$nsA" xmlns:r="$nsR" xmlns:p="$nsP" type="blank" preserve="1">'
        '<p:cSld name="Blank"><p:spTree>$emptyTree</p:spTree></p:cSld>'
        '<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>'
        '</p:sldLayout>';
    files['ppt/slideLayouts/_rels/slideLayout1.xml.rels'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>'
        '</Relationships>';
    files['ppt/theme/theme1.xml'] =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<a:theme xmlns:a="$nsA" name="Office Theme"><a:themeElements>'
        '<a:clrScheme name="Office">'
        '<a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1>'
        '<a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1>'
        '<a:dk2><a:srgbClr val="44546A"/></a:dk2><a:lt2><a:srgbClr val="E7E6E6"/></a:lt2>'
        '<a:accent1><a:srgbClr val="4472C4"/></a:accent1><a:accent2><a:srgbClr val="ED7D31"/></a:accent2>'
        '<a:accent3><a:srgbClr val="A5A5A5"/></a:accent3><a:accent4><a:srgbClr val="FFC000"/></a:accent4>'
        '<a:accent5><a:srgbClr val="5B9BD5"/></a:accent5><a:accent6><a:srgbClr val="70AD47"/></a:accent6>'
        '<a:hlink><a:srgbClr val="0563C1"/></a:hlink><a:folHlink><a:srgbClr val="954F72"/></a:folHlink>'
        '</a:clrScheme>'
        '<a:fontScheme name="Office">'
        '<a:majorFont><a:latin typeface="Calibri Light"/><a:ea typeface=""/><a:cs typeface=""/></a:majorFont>'
        '<a:minorFont><a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/></a:minorFont>'
        '</a:fontScheme>'
        '<a:fmtScheme name="Office">'
        '<a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst>'
        '<a:lnStyleLst>'
        '<a:ln w="6350" cap="flat" cmpd="sng" algn="ctr"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:prstDash val="solid"/></a:ln>'
        '<a:ln w="12700" cap="flat" cmpd="sng" algn="ctr"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:prstDash val="solid"/></a:ln>'
        '<a:ln w="19050" cap="flat" cmpd="sng" algn="ctr"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:prstDash val="solid"/></a:ln>'
        '</a:lnStyleLst>'
        '<a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst>'
        '<a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst>'
        '</a:fmtScheme></a:themeElements></a:theme>';
    for (var i = 0; i < slideTexts.length; i++) {
      final paras = slideTexts[i]
          .map(
            (line) => line.isEmpty
                ? '<a:p><a:endParaRPr lang="en-US"/></a:p>'
                : '<a:p><a:r><a:rPr lang="en-US" sz="1800" dirty="0"/><a:t>${_xmlEscape(line)}</a:t></a:r></a:p>',
          )
          .join();
      files['ppt/slides/slide${i + 1}.xml'] =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<p:sld xmlns:a="$nsA" xmlns:r="$nsR" xmlns:p="$nsP"><p:cSld><p:spTree>$emptyTree'
          '<p:sp><p:nvSpPr><p:cNvPr id="2" name="Content ${i + 1}"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>'
          '<p:spPr><a:xfrm><a:off x="457200" y="457200"/><a:ext cx="8229600" cy="5943600"/></a:xfrm>'
          '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/></p:spPr>'
          '<p:txBody><a:bodyPr wrap="square"><a:normAutofit/></a:bodyPr><a:lstStyle/>$paras</p:txBody>'
          '</p:sp></p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>';
      files['ppt/slides/_rels/slide${i + 1}.xml.rels'] =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
          '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>'
          '</Relationships>';
    }
    return _zip(files);
  }

  // ---------------------------------------------------------------------------
  // OOXML readers (used by Office-to-PDF and unit tests)
  // ---------------------------------------------------------------------------

  List<String> extractDocxParagraphs(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final entry = _entry(archive, 'word/document.xml');
    if (entry == null) throw DocumentException('Not a valid DOCX document.');
    final xml = XmlDocument.parse(utf8.decode(entry.content));
    final paragraphs = <String>[];
    for (final p in xml.descendants.whereType<XmlElement>().where(
      (e) => e.name.local == 'p',
    )) {
      final buffer = StringBuffer();
      for (final node in p.descendants.whereType<XmlElement>()) {
        if (node.name.local == 't') {
          buffer.write(node.innerText);
        } else if (node.name.local == 'tab') {
          buffer.write('\t');
        } else if (node.name.local == 'br') {
          buffer.write('\n');
        }
      }
      paragraphs.add(buffer.toString());
    }
    return paragraphs;
  }

  List<List<String>> extractPptxSlides(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final slideEntries =
        archive.files
            .where(
              (f) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(f.name),
            )
            .toList()
          ..sort((a, b) {
            int numOf(String n) =>
                int.tryParse(
                  RegExp(r'slide(\d+)\.xml').firstMatch(n)?.group(1) ?? '0',
                ) ??
                0;
            return numOf(a.name).compareTo(numOf(b.name));
          });
    if (slideEntries.isEmpty)
      throw DocumentException('Not a valid PPTX presentation.');
    final slides = <List<String>>[];
    for (final entry in slideEntries) {
      final xml = XmlDocument.parse(utf8.decode(entry.content));
      final lines = <String>[];
      for (final p in xml.descendants.whereType<XmlElement>().where(
        (e) => e.name.local == 'p',
      )) {
        final text = p.descendants
            .whereType<XmlElement>()
            .where((e) => e.name.local == 't')
            .map((e) => e.innerText)
            .join();
        if (text.trim().isNotEmpty) lines.add(text);
      }
      slides.add(lines);
    }
    return slides;
  }

  List<XlsxSheet> extractXlsxSheets(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final sharedEntry = _entry(archive, 'xl/sharedStrings.xml');
    final shared = <String>[];
    if (sharedEntry != null) {
      final xml = XmlDocument.parse(utf8.decode(sharedEntry.content));
      for (final si in xml.descendants.whereType<XmlElement>().where(
        (e) => e.name.local == 'si',
      )) {
        shared.add(
          si.descendants
              .whereType<XmlElement>()
              .where((e) => e.name.local == 't')
              .map((e) => e.innerText)
              .join(),
        );
      }
    }
    final sheetEntries =
        archive.files
            .where(
              (f) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(f.name),
            )
            .toList()
          ..sort((a, b) {
            int numOf(String n) =>
                int.tryParse(
                  RegExp(r'sheet(\d+)\.xml').firstMatch(n)?.group(1) ?? '0',
                ) ??
                0;
            return numOf(a.name).compareTo(numOf(b.name));
          });
    if (sheetEntries.isEmpty)
      throw DocumentException('Not a valid XLSX workbook.');
    final sheets = <XlsxSheet>[];
    var index = 1;
    for (final entry in sheetEntries) {
      final xml = XmlDocument.parse(utf8.decode(entry.content));
      final rows = <List<String>>[];
      for (final row in xml.descendants.whereType<XmlElement>().where(
        (e) => e.name.local == 'row',
      )) {
        final cells = <String>[];
        for (final c in row.childElements.where((e) => e.name.local == 'c')) {
          final type = c.getAttribute('t') ?? '';
          String value = '';
          if (type == 's') {
            final v = c.childElements
                .where((e) => e.name.local == 'v')
                .firstOrNull
                ?.innerText;
            final i = int.tryParse(v ?? '');
            value = (i != null && i >= 0 && i < shared.length) ? shared[i] : '';
          } else if (type == 'inlineStr') {
            value = c.descendants
                .whereType<XmlElement>()
                .where((e) => e.name.local == 't')
                .map((e) => e.innerText)
                .join();
          } else {
            value =
                c.childElements
                    .where((e) => e.name.local == 'v')
                    .firstOrNull
                    ?.innerText ??
                '';
          }
          cells.add(value);
        }
        rows.add(cells);
      }
      sheets.add(XlsxSheet('Sheet $index', rows));
      index++;
    }
    return sheets;
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<Uint8List> _readBytes(String path) async {
    final f = File(path);
    if (!f.existsSync())
      throw DocumentException('File not found: ${f.uri.pathSegments.last}');
    return f.readAsBytes();
  }

  ArchiveFile? _entry(Archive archive, String name) {
    for (final f in archive.files) {
      if (f.name == name) return f;
    }
    return null;
  }

  Uint8List _zip(Map<String, String> files) {
    final archive = Archive();
    files.forEach((name, content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    });
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  String _xmlEscape(String input) => input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  String _columnName(int index) {
    var n = index + 1;
    var name = '';
    while (n > 0) {
      final rem = (n - 1) % 26;
      name = String.fromCharCode(65 + rem) + name;
      n = (n - 1) ~/ 26;
    }
    return name;
  }
}

class XlsxSheet {
  XlsxSheet(this.name, this.rows);
  final String name;
  final List<List<String>> rows;
}
