import 'package:flutter/material.dart';

enum ToolCategory { pdf, image }

class ToolDefinition {
  const ToolDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.tint,
    this.category = ToolCategory.pdf,
    this.acceptedExtensions = const ['pdf'],
    this.minFiles = 1,
    this.maxFiles,
    this.isNew = false,
    this.isPro = false,
    this.needsPicker = true,
    this.featured = false,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final Color tint;
  final ToolCategory category;
  final List<String> acceptedExtensions;
  final int minFiles;
  final int? maxFiles;
  final bool isNew;

  /// Pro tools require an active Pro subscription, or a rewarded video for a
  /// single use. They do not consume the 3 daily free tasks.
  final bool isPro;
  final bool needsPicker;
  final bool featured;

  bool accepts(String extension) =>
      acceptedExtensions.contains(extension.toLowerCase());
}

const _images = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'tif', 'tiff'];

const List<ToolDefinition> kPdfTools = [
  ToolDefinition(
    id: 'merge',
    title: 'Merge PDF',
    description:
        'Combine several PDF files into a single one, in the order you want.',
    icon: Icons.call_merge_rounded,
    color: Color(0xFFFF7A66),
    tint: Color(0xFFFFE1DA),
    minFiles: 2,
    featured: true,
  ),
  ToolDefinition(
    id: 'split',
    title: 'Split PDF',
    description:
        'Separate one page or a set of pages into independent PDF files.',
    icon: Icons.call_split_rounded,
    color: Color(0xFFFF7A66),
    tint: Color(0xFFFFE1DA),
  ),
  ToolDefinition(
    id: 'compress',
    title: 'Compress PDF',
    description:
        'Reduce your PDF file size while keeping the best possible quality.',
    icon: Icons.compress_rounded,
    color: Color(0xFF9CCB86),
    tint: Color(0xFFE6F3DF),
  ),
  ToolDefinition(
    id: 'pdf_to_word',
    title: 'PDF to Word',
    description: 'Convert your PDF files into editable DOCX documents.',
    icon: Icons.article_rounded,
    color: Color(0xFF6F9CEB),
    tint: Color(0xFFDCE8FB),
    featured: true,
    isPro: true,
  ),
  ToolDefinition(
    id: 'pdf_to_powerpoint',
    title: 'PDF to PowerPoint',
    description: 'Turn PDF files into editable PPTX presentations.',
    icon: Icons.slideshow_rounded,
    color: Color(0xFFFF8A65),
    tint: Color(0xFFFFE3D8),
    featured: true,
    isPro: true,
  ),
  ToolDefinition(
    id: 'pdf_to_excel',
    title: 'PDF to Excel',
    description:
        'Pull data from your PDF files into editable XLSX spreadsheets.',
    icon: Icons.table_chart_rounded,
    color: Color(0xFF7CC576),
    tint: Color(0xFFE0F2DE),
    featured: true,
    isPro: true,
  ),
  ToolDefinition(
    id: 'word_to_pdf',
    title: 'Word to PDF',
    description: 'Convert DOCX files to PDF for easy reading and sharing.',
    icon: Icons.description_rounded,
    color: Color(0xFF6F9CEB),
    tint: Color(0xFFDCE8FB),
    acceptedExtensions: ['docx', 'doc'],
  ),
  ToolDefinition(
    id: 'powerpoint_to_pdf',
    title: 'PowerPoint to PDF',
    description: 'Convert PPTX presentations to PDF.',
    icon: Icons.picture_as_pdf_rounded,
    color: Color(0xFFFF8A65),
    tint: Color(0xFFFFE3D8),
    acceptedExtensions: ['pptx', 'ppt'],
  ),
  ToolDefinition(
    id: 'excel_to_pdf',
    title: 'Excel to PDF',
    description:
        'Convert XLSX spreadsheets to PDF for easy reading and sharing.',
    icon: Icons.table_view_rounded,
    color: Color(0xFF7CC576),
    tint: Color(0xFFE0F2DE),
    acceptedExtensions: ['xlsx', 'xls'],
  ),
  ToolDefinition(
    id: 'edit_pdf',
    title: 'Edit PDF',
    description: 'Edit existing content or add text and annotations to a PDF.',
    icon: Icons.edit_note_rounded,
    color: Color(0xFFC38BD6),
    tint: Color(0xFFF0E1F6),
    isPro: true,
  ),
  ToolDefinition(
    id: 'pdf_to_jpg',
    title: 'PDF to JPG',
    description: 'Convert each PDF page to a JPG image or extract page images.',
    icon: Icons.image_rounded,
    color: Color(0xFFF5C84B),
    tint: Color(0xFFFCF0C8),
  ),
  ToolDefinition(
    id: 'image_to_pdf',
    title: 'Image to PDF',
    description: 'Convert images to PDF and set the orientation and margins.',
    icon: Icons.photo_library_rounded,
    color: Color(0xFFF5C84B),
    tint: Color(0xFFFCF0C8),
    acceptedExtensions: _images,
    maxFiles: 100,
  ),
  ToolDefinition(
    id: 'page_numbers',
    title: 'Page Numbers',
    description: 'Add page numbers to your PDF with custom style and position.',
    icon: Icons.format_list_numbered_rounded,
    color: Color(0xFFC38BD6),
    tint: Color(0xFFF0E1F6),
  ),
  ToolDefinition(
    id: 'watermark',
    title: 'Watermark',
    description:
        'Stamp text or an image over your PDF and set its position and style.',
    icon: Icons.branding_watermark_rounded,
    color: Color(0xFFC38BD6),
    tint: Color(0xFFF0E1F6),
  ),
  ToolDefinition(
    id: 'rotate_pdf',
    title: 'Rotate PDF',
    description:
        'Rotate the pages in one or more of your PDF files, all at once.',
    icon: Icons.rotate_right_rounded,
    color: Color(0xFFC38BD6),
    tint: Color(0xFFF0E1F6),
    maxFiles: 20,
  ),
  ToolDefinition(
    id: 'unlock_pdf',
    title: 'Unlock PDF',
    description:
        'Remove the password from your PDF so you can use it without limits.',
    icon: Icons.lock_open_rounded,
    color: Color(0xFF6F9CEB),
    tint: Color(0xFFDCE8FB),
    isPro: true,
  ),
  ToolDefinition(
    id: 'protect_pdf',
    title: 'Protect PDF',
    description:
        'Add a password to your PDF file to prevent unauthorized access.',
    icon: Icons.lock_rounded,
    color: Color(0xFF6F9CEB),
    tint: Color(0xFFDCE8FB),
    isPro: true,
  ),
  ToolDefinition(
    id: 'organize_pdf',
    title: 'Organize PDF',
    description:
        'Reorder, delete, or rotate pages to organize your PDF document.',
    icon: Icons.dashboard_customize_rounded,
    color: Color(0xFF9CCB86),
    tint: Color(0xFFE6F3DF),
  ),
  ToolDefinition(
    id: 'repair_pdf',
    title: 'Repair PDF',
    description:
        'Repair corrupted PDF files and recover data from damaged ones.',
    icon: Icons.build_circle_rounded,
    color: Color(0xFF7CC576),
    tint: Color(0xFFE0F2DE),
    isPro: true,
  ),
  ToolDefinition(
    id: 'sign_pdf',
    title: 'Sign PDF',
    description:
        'Draw your signature and place it on any page of your document.',
    icon: Icons.draw_rounded,
    color: Color(0xFF6F9CEB),
    tint: Color(0xFFDCE8FB),
    isPro: true,
  ),
  ToolDefinition(
    id: 'extract_txt',
    title: 'Extract TXT',
    description: 'Pull the text out of your PDF into a plain text file.',
    icon: Icons.text_snippet_rounded,
    color: Color(0xFF7CC576),
    tint: Color(0xFFE0F2DE),
  ),
  ToolDefinition(
    id: 'create_pdf',
    title: 'Create PDF',
    description: 'Create a new PDF document from scratch or from your content.',
    icon: Icons.note_add_rounded,
    color: Color(0xFFFF7A66),
    tint: Color(0xFFFFE1DA),
    needsPicker: false,
  ),
  ToolDefinition(
    id: 'ocr_pdf',
    title: 'OCR PDF',
    description:
        'Turn your scanned PDF files into searchable and selectable text.',
    icon: Icons.document_scanner_rounded,
    color: Color(0xFF9CCB86),
    tint: Color(0xFFE6F3DF),
    isPro: true,
  ),
  ToolDefinition(
    id: 'pdf_to_pdfa',
    title: 'PDF to PDF/A',
    description: 'Convert PDF documents to PDF/A conformance.',
    icon: Icons.verified_rounded,
    color: Color(0xFF6F9CEB),
    tint: Color(0xFFDCE8FB),
    isNew: true,
  ),
  ToolDefinition(
    id: 'crop_pdf',
    title: 'Crop PDF',
    description:
        'Crop margins of PDF documents or select specific areas, then apply the changes to one page or the whole document.',
    icon: Icons.crop_rounded,
    color: Color(0xFFC38BD6),
    tint: Color(0xFFF0E1F6),
    isNew: true,
  ),
];

const List<ToolDefinition> kImageTools = [
  ToolDefinition(
    id: 'compress_image',
    title: 'Compress image',
    description: 'Reduce the file size of your JPG, PNG or GIF images.',
    icon: Icons.compress_rounded,
    color: Color(0xFF8AB4F8),
    tint: Color(0xFFDCE8FB),
    category: ToolCategory.image,
    acceptedExtensions: _images,
    maxFiles: 50,
  ),
  ToolDefinition(
    id: 'convert_to_jpg',
    title: 'Convert to JPG',
    description: 'Convert PNG, GIF, BMP or WEBP images to JPG.',
    icon: Icons.image_rounded,
    color: Color(0xFF8AB4F8),
    tint: Color(0xFFDCE8FB),
    category: ToolCategory.image,
    acceptedExtensions: _images,
    maxFiles: 50,
  ),
  ToolDefinition(
    id: 'convert_from_jpg',
    title: 'Convert from JPG',
    description: 'Convert your JPG images into PNG format, all at once.',
    icon: Icons.photo_rounded,
    color: Color(0xFF8AB4F8),
    tint: Color(0xFFDCE8FB),
    category: ToolCategory.image,
    acceptedExtensions: ['jpg', 'jpeg'],
    maxFiles: 50,
  ),
  ToolDefinition(
    id: 'resize_image',
    title: 'Resize image',
    description: 'Resize images by percentage or to exact pixel dimensions.',
    icon: Icons.aspect_ratio_rounded,
    color: Color(0xFF8AB4F8),
    tint: Color(0xFFDCE8FB),
    category: ToolCategory.image,
    acceptedExtensions: _images,
    maxFiles: 50,
  ),
];

final List<ToolDefinition> kAllTools = [...kPdfTools, ...kImageTools];

ToolDefinition? toolById(String id) {
  for (final t in kAllTools) {
    if (t.id == id) return t;
  }
  return null;
}
