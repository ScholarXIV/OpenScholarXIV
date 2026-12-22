import 'package:arxiv/models/paper.dart';
import 'package:arxiv/services/author_parser.dart';

class CitationFormatter {
  static String bibtex(Paper paper) {
    final arxivId = _baseArxivId(paper);
    final year = _yearFromDate(paper.publishedAt);
    final fields = <String>[
      'title={${_escapeBibtex(_texTitle(paper))}}',
      'author={${_authorsForBibtex(paper)}}',
      if (year.isNotEmpty) 'year={$year}',
      'eprint={$arxivId}',
      'archivePrefix={arXiv}',
      if (paper.primaryCategory.isNotEmpty)
        'primaryClass={${paper.primaryCategory}}',
      'url={${abstractUrl(paper)}}',
    ];

    return "@article{${bibtexKey(paper)},\n"
        "${fields.map((field) => "  $field").join(",\n")}\n"
        "}";
  }

  static String apa(Paper paper) {
    final year = _yearFromDate(paper.publishedAt);
    final yearText = year.isEmpty ? "n.d." : year;
    final arxivId = _baseArxivId(paper);

    return "${paper.authors}. ($yearText). ${_texTitle(paper)}. arXiv:$arxivId. ${abstractUrl(paper)}";
  }

  static String abstractUrl(Paper paper) {
    if (paper.abstractUrl.trim().isNotEmpty) {
      return paper.abstractUrl.trim();
    }

    final id = paper.id.trim();
    if (id.startsWith("http")) {
      return id.replaceFirst("/pdf/", "/abs/");
    }

    return "https://arxiv.org/abs/$id";
  }

  static String bibtexKey(Paper paper) {
    return "arxiv_${_baseArxivId(paper).replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}";
  }

  static String _authorsForBibtex(Paper paper) {
    // BibTeX reads a comma as "Last, First", so names like "Davis, Jr" need braces.
    return AuthorParser.authorsForPaper(paper)
        .map((author) => author.contains(",") ? "{$author}" : author)
        .join(" and ");
  }

  /// The arXiv ID without its version. IDs from before April 2007 need their
  /// archive, such as "hep-th/9711200", which [Paper.id] leaves out.
  static String _baseArxivId(Paper paper) {
    final legacyId = RegExp(r'([A-Za-z-]+(?:\.[A-Z]{2})?/\d{7})(?:v\d+)?$');
    for (final value in [paper.id, paper.abstractUrl]) {
      final match = legacyId.firstMatch(value.trim());
      if (match != null) return match.group(1)!;
    }

    final trimmedId = paper.id.trim();
    final lastSegment = trimmedId.substring(trimmedId.lastIndexOf("/") + 1);
    return lastSegment.replaceFirst(RegExp(r'v\d+$'), '');
  }

  /// The title with "$" around math, as arXiv sends it. [Paper.title] uses
  /// "\(" and "\)" instead, for display.
  static String _texTitle(Paper paper) {
    final rawTitle = paper.rawEntry["title"];
    final title = rawTitle is Map ? rawTitle[r"$"]?.toString() ?? "" : "";
    if (title.trim().isNotEmpty) {
      return title
          .replaceAll(r'\\n', ' ') // how xml2json writes a line break
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    return paper.title
        .replaceAll(RegExp(r'\\\( ?'), r'$')
        .replaceAll(RegExp(r' ?\\\)'), r'$');
  }

  static String _yearFromDate(String date) {
    final trimmedDate = date.trim();
    if (trimmedDate.length >= 4) {
      return trimmedDate.substring(0, 4);
    }
    return "";
  }

  static String _escapeBibtex(String value) {
    // Titles are already TeX, so only escape characters that would break them.
    final escaped = value.replaceAllMapped(
      RegExp(r'(?<!\\)[&%#]'),
      (match) => '\\${match[0]}',
    );
    if (_hasBalancedBraces(escaped)) return escaped;
    return escaped.replaceAll(RegExp(r'[{}]'), '');
  }

  static bool _hasBalancedBraces(String value) {
    var depth = 0;
    for (final match in RegExp(r'\\.|[{}]').allMatches(value)) {
      if (match[0] == '{') depth++;
      if (match[0] == '}' && --depth < 0) return false;
    }
    return depth == 0;
  }
}
