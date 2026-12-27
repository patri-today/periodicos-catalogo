// Generado por tool/noticia_del_dia/generar.py del proyecto de la app: no lo edites aquí.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ñ': 'n', 'ç': 'c',
};
String fold(String s) {
  final text = s.toLowerCase();
  StringBuffer? out;
  for (var i = 0; i < text.length; i++) {
    final plain = text.codeUnitAt(i) < 0x80 ? null : _accents[text[i]];
    if (plain != null) out ??= StringBuffer(text.substring(0, i));
    out?.write(plain ?? text[i]);
  }
  return out?.toString() ?? text;
}
String bareHost(String url) =>
    (Uri.tryParse(url)?.host ?? '').toLowerCase().replaceFirst('www.', '');
class Newspaper {
  const Newspaper({
    this.id,
    required this.name,
    required this.url,
    required this.countryCode,
    required this.categoryId,
    required this.language,
    this.isFavorite = false,
    this.rssUrl,
  });
  final int? id;
  final String name, url, countryCode, language;
  final int categoryId;
  final bool isFavorite;
  final String? rssUrl;
  factory Newspaper.fromMap(Map<String, Object?> m) => Newspaper(
        id: m['id'] as int?,
        name: m['name'] as String? ?? '',
        url: m['url'] as String? ?? '',
        countryCode: m['countryCode'] as String? ?? '',
        categoryId: (m['categoryId'] as num?)?.toInt() ?? 1,
        language: m['language'] as String? ?? '',
        isFavorite: m['isFavorite'] == 1 || m['isFavorite'] == true,
        rssUrl: m['rssUrl'] as String?,
      );
  Map<String, Object?> toMap() => {
        'id': ?id,
        'name': name,
        'url': url,
        'countryCode': countryCode,
        'categoryId': categoryId,
        'language': language,
        'isFavorite': isFavorite ? 1 : 0,
        'rssUrl': rssUrl,
      };
  bool sameAs(Newspaper o) => url == o.url || name == o.name;
}
class News {
  const News({
    required this.title,
    required this.link,
    this.imageUrl,
    this.dateMillis = 0,
    this.sourceName = '',
    this.sourceUrl = '',
  });
  final String title, link, sourceName, sourceUrl;
  final String? imageUrl;
  final int dateMillis;
  factory News.fromMap(Map<String, Object?> m) => News(
        title: m['title'] as String,
        link: m['link'] as String,
        imageUrl: m['imageUrl'] as String?,
        dateMillis: (m['pubDateMillis'] as num?)?.toInt() ?? 0,
        sourceName: m['sourceName'] as String? ?? '',
        sourceUrl: m['sourceUrl'] as String? ?? '',
      );
  Map<String, Object?> toMap() => {
        'title': title,
        'link': link,
        'imageUrl': imageUrl,
        'pubDateMillis': dateMillis,
        'sourceName': sourceName,
        'sourceUrl': sourceUrl,
      };
}
List<News> parseFeed(
  Uint8List bytes, {
  String? contentType,
  required String sourceName,
  required String sourceUrl,
  int limit = 30,
}) {
  final text = decodeFeed(bytes, contentType);
  XmlDocument doc;
  try {
    doc = XmlDocument.parse(text);
  } on XmlException {
    try {
      doc = XmlDocument.parse(
          text.replaceAll(RegExp(r'&(?!(#\d+|#x[0-9a-fA-F]+|\w+);)'), '&amp;'));
    } on XmlException {
      return const [];
    }
  }
  if (doc.rootElement.localName == 'urlset') {
    final all = [
      for (final e in doc.rootElement.childElements)
        ?_fromSitemap(e, sourceName, sourceUrl),
    ]..sort((a, b) => b.dateMillis.compareTo(a.dateMillis));
    return all.take(limit).toList();
  }
  final news = <News>[];
  for (final item in doc.descendantElements
      .where((e) => e.localName == 'item' || e.localName == 'entry')) {
    final title = _plain(_child(item, const ['title']));
    final link = _link(item);
    if (title.isEmpty || link == null) continue;
    news.add(News(
      title: title,
      link: link,
      imageUrl: _image(item),
      dateMillis: parseFeedDate(
              _child(item, const ['pubDate', 'published', 'date', 'updated'])) ??
          0,
      sourceName: sourceName,
      sourceUrl: sourceUrl,
    ));
    if (news.length >= limit) break;
  }
  return news;
}
News? _fromSitemap(XmlElement url, String sourceName, String sourceUrl) {
  XmlElement? child(String name) =>
      url.childElements.where((e) => e.localName == name).firstOrNull;
  final info = child('news'), image = child('image');
  final link = _child(url, const ['loc']);
  if (info == null || !link.startsWith('http')) return null;
  final title = _plain(_child(info, const ['title']));
  if (title.isEmpty) return null;
  final photo = image == null ? '' : _child(image, const ['loc']);
  return News(
    title: title,
    link: link,
    imageUrl:
        photo.startsWith('http') ? photo.replaceFirst('http://', 'https://') : null,
    dateMillis: parseFeedDate(_child(info, const ['publication_date'])) ?? 0,
    sourceName: sourceName,
    sourceUrl: sourceUrl,
  );
}
String decodeFeed(Uint8List bytes, String? contentType) {
  final head = latin1.decode(bytes.sublist(0, bytes.length.clamp(0, 200)));
  final charset = (RegExp(r'''encoding=["']([\w-]+)''').firstMatch(head)?[1] ??
          RegExp(r'charset=([\w-]+)').firstMatch(contentType ?? '')?[1] ??
          'utf-8')
      .toLowerCase();
  var text = charset.startsWith('iso-8859') || charset == 'windows-1252'
      ? latin1.decode(bytes)
      : utf8.decode(bytes, allowMalformed: true);
  final root = RegExp(r'<((?:\w+:)?(?:rss|feed|RDF|urlset))[\s>]').firstMatch(text);
  if (root == null) return text;
  final close = '</${root[1]}>';
  final end = text.lastIndexOf(close);
  return text.substring(root.start, end < 0 ? null : end + close.length);
}
String _child(XmlElement item, List<String> names) {
  for (final name in names) {
    for (final e in item.childElements) {
      if (e.localName == name && e.namespacePrefix != 'media') {
        final text = e.innerText.trim();
        if (text.isNotEmpty) return text;
      }
    }
  }
  return '';
}
String _plain(String text) =>
    (html.parseFragment(text).text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
String? _link(XmlElement item) {
  String? found;
  for (final e in item.childElements.where((e) => e.localName == 'link')) {
    final href = e.getAttribute('href');
    if (href == null) {
      if (e.innerText.trim().isNotEmpty) found ??= e.innerText.trim();
    } else if ((e.getAttribute('rel') ?? 'alternate') == 'alternate') {
      found ??= href.trim();
    }
  }
  found ??= _child(item, const ['guid', 'id']);
  if (found.startsWith('//')) found = 'https:$found';
  return found.startsWith('http://') || found.startsWith('https://') ? found : null;
}
final _imageExt = RegExp(r'\.(jpe?g|png|webp|gif)(\?|$)', caseSensitive: false);
String? _image(XmlElement item) {
  String? clean(String? url) {
    if (url == null) return null;
    final u = url.trim().startsWith('//') ? 'https:${url.trim()}' : url.trim();
    return u.startsWith('http') ? u.replaceFirst('http://', 'https://') : null;
  }
  final all = item.descendantElements.toList();
  for (final e in all.where((e) =>
      e.localName == 'content' && e.namespacePrefix == 'media')) {
    final type = e.getAttribute('type') ?? '';
    final medium = e.getAttribute('medium') ?? '';
    if (type.startsWith('video') || medium == 'video') continue;
    final url = clean(e.getAttribute('url'));
    if (url != null) return url;
  }
  for (final e in all.where((e) => e.localName == 'thumbnail')) {
    final url = clean(e.getAttribute('url'));
    if (url != null) return url;
  }
  for (final e in all.where((e) => e.localName == 'enclosure')) {
    final url = clean(e.getAttribute('url'));
    if (url != null &&
        ((e.getAttribute('type') ?? '').startsWith('image') || _imageExt.hasMatch(url))) {
      return url;
    }
  }
  final image = clean(_child(item, const ['image']));
  if (image != null && !image.contains(RegExp(r'\s'))) return image;
  for (final name in const ['encoded', 'description', 'summary', 'content']) {
    final body = _child(item, [name]);
    if (!body.contains('<img')) continue;
    final url = clean(html.parseFragment(body).querySelector('img[src]')?.attributes['src']);
    if (url != null) return url;
  }
  return null;
}
const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, //
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};
const _zones = {
  'cet': 60, 'cest': 120, 'bst': 60, 'est': -300, 'edt': -240, //
  'cst': -360, 'cdt': -300, 'mst': -420, 'mdt': -360, 'pst': -480, 'pdt': -420,
};
final _rfc822 = RegExp(
    r'(\d{1,2})\s+([A-Za-z]{3})[a-z]*\.?\s+(\d{4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{2}:?\d{2}|[A-Za-z]+)?');
int? parseFeedDate(String raw) {
  final text = raw.trim();
  final m = _rfc822.firstMatch(text);
  if (m == null) return DateTime.tryParse(text)?.millisecondsSinceEpoch;
  final month = _months[m[2]!.toLowerCase()];
  if (month == null) return null;
  final zone = m[7] ?? '';
  var offset = _zones[zone.toLowerCase()] ?? 0;
  if (zone.startsWith(RegExp('[+-]'))) {
    final digits = zone.substring(1).replaceFirst(':', '');
    offset = int.parse(digits.substring(0, 2)) * 60 + int.parse(digits.substring(2));
    if (zone.startsWith('-')) offset = -offset;
  }
  return DateTime.utc(int.parse(m[3]!), month, int.parse(m[1]!), int.parse(m[4]!),
          int.parse(m[5]!), int.parse(m[6] ?? '0'))
      .subtract(Duration(minutes: offset))
      .millisecondsSinceEpoch;
}
List<Uri> feedLinks(String page, Uri base) => [
      for (final e in html.parse(page).querySelectorAll('link[rel~="alternate"][href]'))
        if (RegExp('rss|atom').hasMatch(e.attributes['type'] ?? '') &&
            !RegExp('comment', caseSensitive: false).hasMatch(e.attributes['href']!))
          base.resolve(e.attributes['href']!),
    ];
class NewsRepository {
  NewsRepository([http.Client? client]) : _client = client ?? http.Client();
  final http.Client _client;
  static const _headers = {
    'User-Agent': 'GlobalNewsHub/2.0',
    'Accept': 'application/rss+xml, application/atom+xml, application/xml, text/xml, text/html, */*',
  };
  static const _timeout = Duration(seconds: 12);
  static const _parallel = 8;
  static const _searchTimeout = Duration(seconds: 5);
  static const _searchParallel = 14;
  static const _fresh = Duration(minutes: 10);
  final _recent = <String, ({DateTime at, List<News> news})>{};
  Future<int> fetchAll(
    List<Newspaper> sources,
    void Function(List<News> news) onSource,
  ) =>
      _fetchAll(sources, _parallel, fetchSource, (_, news) {
        if (news.isNotEmpty) onSource(news);
      });
  Future<int> search(
    List<Newspaper> sources,
    void Function(int done, List<News> news) onSource, {
    bool fresh = false,
  }) =>
      _fetchAll(sources, _searchParallel, (source) async {
        final recent = fresh ? null : _recent[source.rssUrl];
        if (recent != null && DateTime.now().difference(recent.at) < _fresh) {
          return recent.news;
        }
        return fetchSource(source, timeout: _searchTimeout);
      }, onSource);
  Future<int> _fetchAll(
    List<Newspaper> sources,
    int parallel,
    Future<List<News>> Function(Newspaper) fetch,
    void Function(int done, List<News> news) onSource,
  ) async {
    final queue = sources.iterator;
    var ok = 0, done = 0;
    Future<void> worker() async {
      while (queue.moveNext()) {
        final news = await fetch(queue.current);
        if (news.isNotEmpty) ok++;
        onSource(++done, news);
      }
    }
    await Future.wait([for (var i = 0; i < parallel; i++) worker()]);
    return ok;
  }
  Future<List<News>> fetchSource(Newspaper source, {Duration timeout = _timeout}) async {
    try {
      final r = await _client
          .get(Uri.parse(source.rssUrl!), headers: _headers)
          .timeout(timeout);
      if (r.statusCode != 200) return const [];
      final bytes = r.bodyBytes;
      final type = r.headers['content-type'];
      final name = source.name, url = source.url;
      final news = await Isolate.run(() =>
          parseFeed(bytes, contentType: type, sourceName: name, sourceUrl: url));
      if (news.isNotEmpty && name.isNotEmpty) {
        _recent.remove(source.rssUrl);
        _recent[source.rssUrl!] = (at: DateTime.now(), news: news);
        if (_recent.length > 250) _recent.remove(_recent.keys.first);
      }
      return news;
    } catch (_) {
      return const [];
    }
  }
  Future<String> downloadCatalog(String url) async {
    final r = await _client.get(Uri.parse(url)).timeout(_timeout);
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}');
    return utf8.decode(r.bodyBytes);
  }
  Future<String?> discoverFeed(Uri home) async {
    final candidates = <Uri>[];
    try {
      final r = await _client.get(home, headers: _headers).timeout(_timeout);
      candidates.addAll(
          feedLinks(utf8.decode(r.bodyBytes, allowMalformed: true), home).take(3));
    } catch (_) {
      return null;
    }
    candidates.addAll([home.resolve('/feed/'), home.resolve('/rss')]);
    for (final uri in candidates.toSet()) {
      final news = await fetchSource(Newspaper(
        name: '', url: '$home', countryCode: '', categoryId: 1, language: '', //
        rssUrl: '$uri',
      ));
      if (news.length >= 3) return '$uri';
    }
    return null;
  }
}
List<News> mixNews(List<List<News>> bySource, {DateTime? now}) {
  final limit = (now ?? DateTime.now())
      .subtract(const Duration(days: 7))
      .millisecondsSinceEpoch;
  int newestFirst(News a, News b) => b.dateMillis.compareTo(a.dateMillis);
  final queues = [
    for (final list in bySource)
      [...list.where((n) => n.dateMillis == 0 || n.dateMillis >= limit)]..sort(newestFirst),
  ];
  final result = <News>[];
  final links = <String>{}, titles = <String>{};
  for (var round = 0; queues.any((q) => q.length > round); round++) {
    final batch = [
      for (final q in queues)
        if (q.length > round) q[round],
    ]..sort(newestFirst);
    for (final n in batch) {
      if (links.add(n.link) && titles.add(n.title.toLowerCase())) result.add(n);
    }
  }
  return result;
}
String outlet(News n) =>
    bareHost(n.sourceUrl.isEmpty ? n.link : n.sourceUrl).toLowerCase();
final _words = RegExp(r'[\p{L}\p{M}\p{N}]+', unicode: true);
final _skip =
    '''para por las del los con sin desde tras entre una unos unas como sobre
que quien cuando donde este esta estos estas ese esa sus han mas pero hasta muy por
hay del todo todos todas cada hoy ayer manana asi tan dos ser son sera nuevo nueva
otros otra otro deja dice primera primer directo ultima hora video live news
the and with for from after into over this that has are new how why amid its his her
les des dans pour par une aux sur est avec qui que plus apres avec pas son ses
com dos das uma pelo pela nao der die das und den von mit ein eine per gli della
dei dell nel alla sul che'''
        .split(RegExp(r'\s+'))
        .toSet();
Set<String> _terms(String title) {
  final words = <String>{};
  for (final m in _words.allMatches(fold(title))) {
    final word = m[0]!;
    if (_skip.contains(word)) continue;
    if (RegExp(r'[\u3400-\u9fff]').hasMatch(word)) {
      for (var i = 1; i < word.length; i++) {
        words.add(word.substring(i - 1, i + 1));
      }
    } else if (word.length >= 3 || int.tryParse(word) != null) {
      words.add(
        word.length > 5 && word.endsWith('s')
            ? word.substring(0, word.length - 1)
            : word,
      );
    }
  }
  return words;
}
bool _comparable(News original, News item) {
  final host = outlet(item);
  if (host.isEmpty ||
      host == outlet(original) ||
      item.link == original.link ||
      (original.sourceName.isNotEmpty &&
          fold(item.sourceName) == fold(original.sourceName))) {
    return false;
  }
  if (original.dateMillis <= 0 || item.dateMillis <= 0) return true;
  final gap = (item.dateMillis - original.dateMillis).abs();
  return gap <= const Duration(hours: 72).inMilliseconds;
}
({double score, int common, int words}) _likeness(Set<String> a, Set<String> b) {
  final common = a.intersection(b);
  return (
    score: a.isEmpty || b.isEmpty ? 0 : 2 * common.length / (a.length + b.length),
    common: common.length,
    words: common.where((t) => int.tryParse(t) == null).length,
  );
}
bool _same(Set<String> a, Set<String> b, {required bool dated}) {
  final (:score, :common, :words) = _likeness(a, b);
  return words >= 2 && (common >= 3 || score >= .78) && score >= (dated ? .42 : .55);
}
List<T> _bestByOutlet<T>(Iterable<({News news, double score, T value})> matches) {
  final best = <String, ({News news, double score, T value})>{};
  for (final m in matches) {
    final host = outlet(m.news);
    final previous = best[host];
    if (previous == null ||
        m.score > previous.score ||
        (m.score == previous.score &&
            m.news.dateMillis > previous.news.dateMillis)) {
      best[host] = m;
    }
  }
  final ordered = best.values.toList()..sort((a, b) => b.score.compareTo(a.score));
  final links = <String>{};
  return [
    for (final m in ordered)
      if (links.add(m.news.link)) m.value,
  ];
}
List<News> similarStories(News original, Iterable<News> candidates) {
  final base = _terms(original.title);
  if (base.length < 2) return [];
  final matches = <({News news, double score, News value})>[];
  for (final item in candidates) {
    if (!_comparable(original, item)) continue;
    final terms = _terms(item.title);
    final dated = original.dateMillis > 0 && item.dateMillis > 0;
    if (!_same(base, terms, dated: dated)) continue;
    matches.add((news: item, score: _likeness(base, terms).score, value: item));
  }
  return _bestByOutlet(matches);
}
bool sameStory(String a, String b) => _same(_terms(a), _terms(b), dated: true);
class TopStory {
  const TopStory(this.lead, this.others, {this.id});
  final String? id;
  final News lead;
  final List<News> others;
  List<News> get all => [lead, ...others];
  int get outlets => others.length + 1;
}
const _routine = {
  'horoscopo', 'horoscope', 'bonoloto', 'euromillones', 'euromillions', 'primitiva', //
  'cupon', 'quiniela', 'santoral', 'crucigrama', 'sudoku', 'wordle', 'crossword',
};
List<TopStory> topStories(
  List<News> pool, {
  int max = 3,
  int minOutlets = 3,
  DateTime? now,
}) {
  final since = (now ?? DateTime.now())
      .subtract(const Duration(hours: 36))
      .millisecondsSinceEpoch;
  final links = <String>{};
  final news = [
    for (final n in pool)
      if (n.dateMillis >= since && links.add(n.link)) n,
  ];
  final terms = [for (final n in news) _terms(n.title)];
  final byTerm = <String, List<int>>{};
  for (var i = 0; i < news.length; i++) {
    if (terms[i].any(_routine.contains)) continue;
    for (final t in terms[i]) {
      (byTerm[t] ??= []).add(i);
    }
  }
  final related = List.generate(news.length, (_) => <int>{});
  final compared = <int>{};
  for (final indexes in byTerm.values) {
    if (indexes.length < 2 || indexes.length > 80) continue;
    for (var a = 0; a < indexes.length; a++) {
      for (var b = a + 1; b < indexes.length; b++) {
        final i = indexes[a], j = indexes[b];
        if (!compared.add(i * news.length + j)) continue;
        if (!_comparable(news[i], news[j]) || !_same(terms[i], terms[j], dated: true)) {
          continue;
        }
        related[i].add(j);
        related[j].add(i);
      }
    }
  }
  final outlets = [
    for (final r in related) {for (final j in r) outlet(news[j])}.length + 1,
  ];
  final order = List.generate(news.length, (i) => i)
    ..sort((a, b) => outlets[a] != outlets[b]
        ? outlets[b].compareTo(outlets[a])
        : news[b].dateMillis.compareTo(news[a].dateMillis));
  final used = <int>{};
  final result = <TopStory>[];
  for (final i in order) {
    if (outlets[i] < minOutlets || result.length == max) break;
    if (used.contains(i) || related[i].any(used.contains)) continue;
    used
      ..add(i)
      ..addAll(related[i]);
    result.add(TopStory(news[i], similarStories(news[i], related[i].map((j) => news[j]))));
  }
  return result;
}
final _id = RegExp(r'^([A-Z]{2,3})-(20\d\d-\d\d-\d\d)$');
DateTime? storyDay(String id) {
  final m = _id.firstMatch(id);
  return m == null ? null : DateTime.tryParse('${m[2]}T00:00:00Z');
}
String storyId(String country, DateTime day) =>
    '$country-${day.toIso8601String().substring(0, 10)}';
bool storyIsOpen(String id, DateTime now) {
  final day = storyDay(id);
  return day != null &&
      now.isAfter(day.subtract(const Duration(hours: 14))) &&
      now.isBefore(day.add(const Duration(hours: 36)));
}
Map<String, TopStory> parseDailyStories(String body) {
  final json = jsonDecode(body);
  if (json is! Map<String, dynamic> || json['stories'] is! List) {
    throw const FormatException('sin noticias del día');
  }
  final result = <String, TopStory>{};
  for (final s in json['stories'] as List) {
    if (s is! Map<String, dynamic> || s['id'] is! String || s['news'] is! List) continue;
    final id = s['id'] as String;
    final news = <News>[];
    for (final n in s['news'] as List) {
      if (n is! Map<String, dynamic>) continue;
      try {
        final item = News.fromMap(n);
        if (item.title.isNotEmpty && item.link.startsWith('http')) news.add(item);
      } on TypeError {
        continue;
      }
    }
    if (storyDay(id) == null || news.length < 2) continue;
    result[_id.firstMatch(id)![1]!] = TopStory(news.first, news.sublist(1), id: id);
  }
  return result;
}
String encodeDailyStories(Iterable<TopStory> stories) =>
    const JsonEncoder.withIndent(' ').convert({
      'stories': [
        for (final s in stories)
          {
            'id': s.id,
            'news': [for (final n in s.all) n.toMap()],
          },
      ],
    });
const _hours = {
  'ES': 1, 'FR': 1, 'DE': 1, 'AT': 1, 'GB': 0, 'SCO': 0, 'IE': 0, //
  'MX': -6, 'AR': -3, 'CO': -5, 'PE': -5, 'CL': -3, 'EC': -5, 'VE': -4, 'UY': -3,
  'DO': -4, 'PA': -5, 'CR': -6, 'SV': -6, 'GT': -6, 'PR': -4, 'CU': -5,
  'US': -5, 'CA': -5, 'IN': 5, 'ZA': 2, 'NG': 1, 'PH': 8,
};
final _sensitive = RegExp(r'suicid|abus[oe]|violaci|viol[eé]e?\b|\brape', caseSensitive: false);
Future<void> main(List<String> args) async {
  final folder = args.isEmpty ? '.' : args.first;
  final file = File('$folder/noticias.json');
  final now = DateTime.now().toUtc();
  final stories = <String, TopStory>{};
  if (file.existsSync()) {
    try {
      stories.addAll(parseDailyStories(file.readAsStringSync()));
    } on FormatException catch (e) {
      stderr.writeln('noticias.json no se entiende y se rehace: $e');
    }
  }
  final before = encodeDailyStories(stories.values);
  stories.removeWhere((_, s) => !storyIsOpen(s.id!, now));
  final catalog = jsonDecode(File('$folder/catalog.json').readAsStringSync());
  final papers = [
    for (final n in (catalog as Map<String, dynamic>)['newspapers'] as List)
      Newspaper.fromMap(n as Map<String, dynamic>),
  ];
  final repository = NewsRepository();
  for (final MapEntry(key: country, value: hours) in _hours.entries) {
    final local = now.add(Duration(hours: hours));
    final id = storyId(country, DateTime.utc(local.year, local.month, local.day));
    if (local.hour < 7 || stories[country]?.id == id) continue;
    final byLanguage = <String, List<Newspaper>>{};
    for (final n in papers) {
      if (n.countryCode == country &&
          (n.rssUrl ?? '').isNotEmpty &&
          (n.categoryId == 1 || n.categoryId == 5)) {
        (byLanguage[n.language] ??= []).add(n);
      }
    }
    if (byLanguage.isEmpty) continue;
    final sources =
        byLanguage.values.reduce((a, b) => b.length > a.length ? b : a);
    final pool = <News>[];
    final ok = await repository.fetchAll(sources, pool.addAll);
    final top = topStories(pool, max: 5, now: now)
        .where((s) => !s.all.any((n) => _sensitive.hasMatch(n.title)))
        .firstOrNull;
    print('$country: $ok de ${sources.length} periódicos, ${pool.length} titulares → '
        '${top == null ? 'nada en común' : '${top.outlets} medios: ${top.lead.title}'}');
    if (top != null) {
      stories[country] = TopStory(top.lead, top.others.take(11).toList(), id: id);
    }
  }
  final after = encodeDailyStories(stories.values);
  if (after != before || !file.existsSync()) file.writeAsStringSync('$after\n');
  exit(0);
}
