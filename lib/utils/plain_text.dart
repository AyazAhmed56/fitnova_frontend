/// Removes Markdown symbols from AI replies so they read as normal text.
String toPlainText(String text) {
  return text
      // Headings and quotes at the start of a line.
      .replaceAll(RegExp(r'^[ \t]*(#{1,6}|>)[ \t]*', multiLine: true), '')
      // Horizontal rules.
      .replaceAll(RegExp(r'^[ \t]*([-*_])(\1|[ \t]){2,}$', multiLine: true), '')
      // "* item" and "- item" lists become bullets.
      .replaceAllMapped(
        RegExp(r'^([ \t]*)[*+-][ \t]+', multiLine: true),
        (m) => '${m[1]}• ',
      )
      // Bold, italic and code markers.
      .replaceAll(RegExp(r'\*+|__|`'), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
