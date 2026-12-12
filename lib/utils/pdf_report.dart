import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const _green = PdfColor.fromInt(0xFF235844);
const _dark = PdfColor.fromInt(0xFF14342A);
const _tint = PdfColor.fromInt(0xFFE8F0E5);
const _line = PdfColor.fromInt(0xFFD8E2D6);
const _ink = PdfColor.fromInt(0xFF1F2933);
const _muted = PdfColor.fromInt(0xFF6B7280);

/// The built-in PDF font only covers Latin-1, so swap or drop other symbols.
String _clean(Object? value) => (value?.toString() ?? '')
    .replaceAll(RegExp('[–—]'), '-')
    .replaceAll(RegExp('[‘’]'), "'")
    .replaceAll(RegExp('[“”]'), '"')
    .replaceAll('•', '-')
    .replaceAll('…', '...')
    .replaceAll('₹', 'Rs ')
    .replaceAll(RegExp(r'[^\x00-\xFF]'), '')
    .trim();

List<String> _lines(Object? value) => [
  for (final e in value is List ? value : [value])
    if (_clean(e).isNotEmpty) _clean(e),
];

pw.Document _document() => pw.Document(
  theme: pw.ThemeData.withFont(
    base: pw.Font.helvetica(),
    bold: pw.Font.helveticaBold(),
  ),
);

pw.Widget _header(String title, String subtitle) => pw.Container(
  width: double.infinity,
  padding: const pw.EdgeInsets.all(18),
  margin: const pw.EdgeInsets.only(bottom: 18),
  decoration: pw.BoxDecoration(
    color: _dark,
    borderRadius: pw.BorderRadius.circular(8),
  ),
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        'FITNOVA',
        style: pw.TextStyle(
          color: const PdfColor.fromInt(0xFFEBC579),
          fontSize: 10,
          letterSpacing: 2,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.SizedBox(height: 6),
      pw.Text(
        _clean(title),
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 22,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.SizedBox(height: 4),
      pw.Text(
        _clean(subtitle),
        style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 10),
      ),
    ],
  ),
);

pw.Widget _footer(pw.Context context) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 10),
  padding: const pw.EdgeInsets.only(top: 6),
  decoration: const pw.BoxDecoration(
    border: pw.Border(top: pw.BorderSide(color: _line)),
  ),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        'FitNova - general guidance, not medical advice',
        style: const pw.TextStyle(fontSize: 8, color: _muted),
      ),
      pw.Text(
        'Page ${context.pageNumber} of ${context.pagesCount}',
        style: const pw.TextStyle(fontSize: 8, color: _muted),
      ),
    ],
  ),
);

pw.Widget _section(String title) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 6, bottom: 8),
  child: pw.Text(
    title,
    style: pw.TextStyle(
      fontSize: 14,
      color: _green,
      fontWeight: pw.FontWeight.bold,
    ),
  ),
);

pw.Widget _cell(
  String text, {
  bool bold = false,
  PdfColor color = _ink,
  pw.TextAlign align = pw.TextAlign.left,
}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 6),
  child: pw.Text(
    text,
    textAlign: align,
    style: pw.TextStyle(
      fontSize: 9,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  ),
);

/// A table whose green heading row repeats on every page it runs onto.
pw.Widget _table(
  List<String> headings,
  List<List<String>> rows,
  List<double> widths,
) => pw.Table(
  border: const pw.TableBorder(
    horizontalInside: pw.BorderSide(color: _line),
    bottom: pw.BorderSide(color: _line),
  ),
  columnWidths: {
    for (var i = 0; i < widths.length; i++) i: pw.FlexColumnWidth(widths[i]),
  },
  children: [
    pw.TableRow(
      repeat: true,
      decoration: const pw.BoxDecoration(color: _green),
      children: [
        for (final h in headings) _cell(h, bold: true, color: PdfColors.white),
      ],
    ),
    for (var r = 0; r < rows.length; r++)
      pw.TableRow(
        decoration: pw.BoxDecoration(color: r.isOdd ? _tint : PdfColors.white),
        children: [for (final value in rows[r]) _cell(value)],
      ),
  ],
);

pw.Widget _target(String label, Object? value) => pw.Expanded(
  child: pw.Container(
    margin: const pw.EdgeInsets.symmetric(horizontal: 3),
    padding: const pw.EdgeInsets.symmetric(vertical: 10),
    decoration: pw.BoxDecoration(
      color: _tint,
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Column(
      children: [
        pw.Text(
          _clean(value).isEmpty ? '-' : _clean(value),
          style: pw.TextStyle(
            fontSize: 13,
            color: _dark,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: _muted)),
      ],
    ),
  ),
);

pw.Widget _bullets(String title, List<String> lines, {bool numbered = false}) =>
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 9,
            color: _green,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 4),
        for (var i = 0; i < lines.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Text(
              '${numbered ? '${i + 1}.' : '-'} ${lines[i]}',
              style: const pw.TextStyle(fontSize: 9, color: _ink),
            ),
          ),
      ],
    );

/// One meal, kept together so a card is never cut across two pages.
pw.Widget _recipe(Map item) => pw.Inseparable(child: _recipeCard(item));

pw.Widget _recipeCard(Map item) => pw.Container(
  margin: const pw.EdgeInsets.only(bottom: 10),
  padding: const pw.EdgeInsets.all(12),
  decoration: pw.BoxDecoration(
    border: pw.Border.all(color: _line),
    borderRadius: pw.BorderRadius.circular(6),
  ),
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        '${_clean(item['time'])}  |  ${_clean(item['type']).toUpperCase()}',
        style: const pw.TextStyle(fontSize: 8, color: _muted),
      ),
      pw.SizedBox(height: 3),
      pw.Text(
        _clean(item['title']),
        style: pw.TextStyle(
          fontSize: 12,
          color: _dark,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.SizedBox(height: 8),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 2,
            child: _bullets('Ingredients', _lines(item['ingredients'])),
          ),
          pw.SizedBox(width: 14),
          pw.Expanded(
            flex: 3,
            child: _bullets(
              'Method',
              _lines(item['instructions']),
              numbered: true,
            ),
          ),
        ],
      ),
    ],
  ),
);

/// Meals worth a recipe card; water and sleep reminders only need a table row.
bool _isMeal(Map item) {
  final type = _clean(item['type']).toLowerCase();
  if (const ['hydration', 'sleep', 'workout', 'wake'].any(type.startsWith)) {
    return false;
  }
  return _lines(item['ingredients']).isNotEmpty;
}

Future<Uint8List> buildDietPlanPdf(
  String dayName,
  Map<String, dynamic> target,
  List<Map<String, dynamic>> timeline,
) {
  final day = dayName.replaceFirstMapped(
    RegExp(r'^day\s*(\d+)$', caseSensitive: false),
    (m) => 'Day ${m[1]}',
  );
  final meals = timeline.where(_isMeal).toList();
  final doc = _document();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(30),
      footer: _footer,
      build: (context) => [
        _header('Diet Plan - $day', 'Your daily targets, schedule and recipes'),
        pw.Row(
          children: [
            _target('CALORIES', target['calories']),
            _target('PROTEIN', target['protein']),
            _target('WATER', target['water']),
            _target('SLEEP', target['sleep']),
          ],
        ),
        pw.SizedBox(height: 14),
        _section('Daily schedule'),
        _table(
          const ['Time', 'Activity', 'What', 'Quantity', 'Calories', 'Protein'],
          [
            for (final item in timeline)
              [
                for (final key in const [
                  'time',
                  'type',
                  'title',
                  'quantity',
                  'calories',
                  'protein',
                ])
                  _clean(item[key]),
              ],
          ],
          const [1.3, 1.5, 2.6, 2, 1.1, 0.9],
        ),
        if (meals.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          _section('Recipes'),
          for (final meal in meals) _recipe(meal),
        ],
      ],
    ),
  );

  return doc.save();
}

/// "nutsSeeds" or "nuts_seeds" becomes "Nuts Seeds".
String _category(String key) => key
    .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
    .split(RegExp(r'[_\s]+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

Future<Uint8List> buildShoppingListPdf(Map<String, dynamic> shopping) {
  final doc = _document();
  final categories = {
    for (final entry in shopping.entries)
      if (_lines(entry.value).isNotEmpty) entry.key: _lines(entry.value),
  };
  final total = categories.values.fold<int>(0, (n, list) => n + list.length);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(30),
      footer: _footer,
      build: (context) => [
        _header(
          'Shopping List',
          '$total items in ${categories.length} categories',
        ),
        for (final entry in categories.entries) ...[
          _table(
            [_clean(_category(entry.key)).toUpperCase(), 'Quantity', 'Bought'],
            [
              for (final item in entry.value)
                // Items are written as "name - quantity".
                item.contains(' - ')
                    ? [
                        item.substring(0, item.lastIndexOf(' - ')),
                        item.substring(item.lastIndexOf(' - ') + 3),
                        '[   ]',
                      ]
                    : [item, '', '[   ]'],
            ],
            const [5, 3, 1],
          ),
          pw.SizedBox(height: 14),
        ],
      ],
    ),
  );

  return doc.save();
}
