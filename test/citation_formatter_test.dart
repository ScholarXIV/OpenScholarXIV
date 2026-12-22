import 'dart:convert';

import 'package:arxiv/models/paper.dart';
import 'package:arxiv/services/citation_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml2json/xml2json.dart';

void main() {
  test('CitationFormatter builds BibTeX, APA, and abstract links', () {
    final paper = Paper(
      '1234.56789v2',
      'A useful research paper',
      'A sample abstract.',
      '2026-01-02',
      'Ada Lovelace, Alan Turing',
      abstractUrl: 'https://arxiv.org/abs/1234.56789v2',
      primaryCategory: 'cs.AI',
    );

    expect(CitationFormatter.bibtexKey(paper), 'arxiv_1234_56789');
    expect(CitationFormatter.abstractUrl(paper), paper.abstractUrl);
    expect(
      CitationFormatter.apa(paper),
      'Ada Lovelace, Alan Turing. (2026). A useful research paper. arXiv:1234.56789. https://arxiv.org/abs/1234.56789v2',
    );
    expect(
      CitationFormatter.bibtex(paper),
      contains('author={Ada Lovelace and Alan Turing}'),
    );
    expect(CitationFormatter.bibtex(paper), contains('year={2026}'));
    expect(CitationFormatter.bibtex(paper), contains('primaryClass={cs.AI}'));
  });

  test('CitationFormatter falls back to arXiv abstract URL from paper ID', () {
    final paper = Paper(
      'hep-th/9901001v1',
      'A legacy arXiv paper',
      'A sample abstract.',
      '',
      'Grace Hopper',
    );

    expect(
      CitationFormatter.abstractUrl(paper),
      'https://arxiv.org/abs/hep-th/9901001v1',
    );
  });

  test('CitationFormatter cites an older arXiv entry correctly', () {
    final paper = _paperFromFeed(r"""
<feed xmlns="http://www.w3.org/2005/Atom"><entry>
  <id>http://arxiv.org/abs/hep-th/9901001v3</id>
  <published>1999-01-01T00:00:00Z</published>
  <title>The $\mathcal{N}=4$ limit of $SU(N)$
  theories &amp; gravity</title>
  <summary>A sample abstract.</summary>
  <author><name>Grace Hopper</name></author>
  <author><name>Alan Turing, Jr</name></author>
  <link href="http://arxiv.org/abs/hep-th/9901001v3" rel="alternate" type="text/html"/>
</entry></feed>""");

    expect(CitationFormatter.bibtexKey(paper), 'arxiv_hep_th_9901001');
    final bibtex = CitationFormatter.bibtex(paper);
    expect(bibtex, contains('eprint={hep-th/9901001}'));
    expect(
      bibtex,
      contains(
        r'title={The $\mathcal{N}=4$ limit of $SU(N)$ theories \& gravity}',
      ),
    );
    expect(bibtex, contains('author={Grace Hopper and {Alan Turing, Jr}}'));
    expect(
      CitationFormatter.apa(paper),
      contains(
        r'The $\mathcal{N}=4$ limit of $SU(N)$ theories & gravity. arXiv:hep-th/9901001.',
      ),
    );
  });

  test('CitationFormatter restores math in papers saved without raw data', () {
    Paper paper(String title) =>
        Paper('2401.00001v1', title, '', '2024-01-01', 'Ada Lovelace');

    expect(
      CitationFormatter.bibtex(paper(r'On \( SU(2) \) and \( \beta \) decay')),
      contains(r'title={On $SU(2)$ and $\beta$ decay}'),
    );
    expect(
      CitationFormatter.bibtex(paper('An unbalanced } title')),
      contains('title={An unbalanced  title}'),
    );
  });
}

Paper _paperFromFeed(String xml) {
  Map<String, dynamic> entry(String jsonText) =>
      json.decode(jsonText)["feed"]["entry"] as Map<String, dynamic>;

  return Paper.fromJson(
    entry((Xml2Json()..parse(xml)).toParker()),
    rawEntry: entry((Xml2Json()..parse(xml)).toBadgerfish()),
  );
}
