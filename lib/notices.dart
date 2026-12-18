import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'settings.dart';
import 'style.dart';

class Notice {
  final String title, url, img;
  const Notice(this.title, this.url, [this.img = '']);
}

class NewsSource {
  final String key, label, url;
  const NewsSource(this.key, this.label, this.url);
}

// BOESL (boesl.gov.bd) এর দুটি তালিকা। ইন্টারনেট থাকলে আনে, ফোনে জমা রাখে,
// অফলাইনে জমা থাকা তালিকা দেখায়। কমপক্ষে ২ ঘণ্টা পরপর আনে।
class BoeslNotices {
  static const String home = 'https://boesl.gov.bd/';
  static const String rawUrl =
      'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/notices.json';
  static const List<NewsSource> sources = [
    NewsSource('news', 'সর্বশেষ খবর', 'https://boesl.gov.bd/'),
    NewsSource('board', 'নোটিশ বোর্ড', 'https://boesl.gov.bd/views/latest-news'),
  ];
  static final ValueNotifier<bool> failed = ValueNotifier(false);
  static const Duration _every = Duration(minutes: 10);
  static Timer? _auto;
  // অ্যাপ খোলা থাকলে প্রতি ১০ মিনিটে নিজে নিজে নতুন নোটিশ আনে
  static void startAuto() {
    _auto ??= Timer.periodic(
        const Duration(minutes: 10), (_) => ensure(force: true));
  }
  static final Map<String, ValueNotifier<List<Notice>>> lists = {
    for (final s in sources) s.key: ValueNotifier<List<Notice>>(const [])
  };

  // BOESL Facebook পেজের আলাদা বক্সের উৎস
  static const NewsSource facebookSource = NewsSource(
      'facebook', 'BOESL ফেসবুক পেজ', 'https://www.facebook.com/boesl.gov.bd');

  // Facebook পোস্টের তালিকা (আলাদা বক্সে দেখায়) ও সাইটের দুই তালিকা মিলিয়ে combined
  static final ValueNotifier<List<Notice>> facebook =
      ValueNotifier<List<Notice>>(const []);
  static final ValueNotifier<List<Notice>> combined =
      ValueNotifier<List<Notice>>(const []);

  static void _mergeCombined() {
    final seen = <String>{};
    final out = <Notice>[];
    for (final s in sources) {
      for (final n in lists[s.key]!.value) {
        if (seen.add(n.title)) out.add(n);
      }
    }
    combined.value = out;
  }

  static const String _jsFb =
      r'''(function(){var out=[],seen={};function cl(t){return (t||'').replace(/https?:\/\/\S+/gi,' ').replace(/www\.\S+/gi,' ').replace(/\s+/g,' ').trim()}function lk(a){var as=a.querySelectorAll('a[href]');for(var i=0;i<as.length;i++){var h=as[i].href;if(h.indexOf('/posts/')>=0||h.indexOf('story_fbid')>=0||h.indexOf('/permalink/')>=0||h.indexOf('/videos/')>=0||h.indexOf('/photos/')>=0)return h}return 'https://www.facebook.com/boesl.gov.bd'}function daysAgo(t){t=cl(t);var m=t.match(/(\d+)\s*(m|min|mins|minute|minutes|মিনিট)/i);if(m)return 0;m=t.match(/(\d+)\s*(h|hr|hrs|hour|hours|ঘণ্টা)/i);if(m)return 0;m=t.match(/(\d+)\s*(d|day|days|দিন)/i);if(m)return parseInt(m[1]);m=t.match(/(\d+)\s*(w|week|weeks|সপ্তাহ)/i);if(m)return parseInt(m[1])*7;m=t.match(/(\d+)\s*(mo|month|months|মাস)/i);if(m)return parseInt(m[1])*30;var months={january:0,february:1,march:2,april:3,may:4,june:5,july:6,august:7,september:8,october:9,november:10,december:11};m=t.match(/(january|february|march|april|may|june|july|august|september|october|november|december)\s+(\d{1,2})/i);if(m){var now=new Date();var d=new Date(now.getFullYear(),months[m[1].toLowerCase()],parseInt(m[2]));var diff=Math.floor((now-d)/86400000);if(diff<0)diff+=365;return diff}m=t.match(/(\d{1,2})\s+(january|february|march|april|may|june|july|august|september|october|november|december)/i);if(m){var now2=new Date();var d2=new Date(now2.getFullYear(),months[m[2].toLowerCase()],parseInt(m[1]));var diff2=Math.floor((now2-d2)/86400000);if(diff2<0)diff2+=365;return diff2}return -1}function good(t){t=cl(t);if(t.length<15)return false;if(/^(Like|Comment|Share|Follow|Log in|Sign up|See more|See translation|BOESL|Bangladesh Overseas|Facebook|Home|Watch|Marketplace|Groups|Menu|Search|Notifications|Photos|Videos|About|Posts|Community|Reviews|Public|Just now)/i.test(t))return false;if(/^[\d\s·:.,-]+$/.test(t))return false;if(/^\d+\s*(m|h|d|w|min|hr|day|week)/i.test(t))return false;if(/mobile|number or|email|password|log in|forgot|create account|sign up|see more/i.test(t))return false;var bn=(t.match(/[ঀ-ॿ]/g)||[]).length;if(bn<10)return false;var letters=(t.match(/[ঀ-ॿa-zA-Z]/g)||[]).length;if(letters<12)return false;if(t.split(' ').length<3)return false;return true}function headline(txt){var lines=(txt||'').split('\n');for(var i=0;i<lines.length;i++){var L=cl(lines[i]).replace(/^BOESL\s+/,'');if(good(L)){L=L.split('·')[0].trim();if(L.length>180)L=L.slice(0,180);return L}}return ''}function add(txt,u){var d=daysAgo(txt);if(d>5)return;var h=headline(txt);if(!h)return;if(seen[h])return;seen[h]=1;out.push({t:h,u:u})}document.querySelectorAll('[role="article"]').forEach(function(a){add(a.innerText,lk(a))});if(!out.length){document.querySelectorAll('div').forEach(function(d){var a=d.querySelector('a[href*="story_fbid"],a[href*="/posts/"],a[href*="/permalink/"]');if(!a)return;add(d.innerText,a.href)})}if(!out.length){var lines=(document.body?document.body.innerText:'').split('\n');lines.forEach(function(L){if(good(L))add(L,'https://www.facebook.com/boesl.gov.bd')})}return JSON.stringify(out.slice(0,10))})()''';

  static Future<List<Notice>> _scrapeFb(String url) async {
    final done = Completer<List<Notice>>();
    try {
      late final WebViewController c;
      c = WebViewController();
      await c.setJavaScriptMode(JavaScriptMode.unrestricted);
      await c.setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) async {
          // পোস্ট ধীরে লোড হয়: স্ক্রল করে কয়েকবার চেষ্টা করা হয়
          for (var i = 0; i < 5 && !done.isCompleted; i++) {
            await Future<void>.delayed(Duration(seconds: i == 0 ? 6 : 4));
            try {
              await c.runJavaScript(
                  'window.scrollTo(0, document.body.scrollHeight);');
            } catch (_) {}
            await Future<void>.delayed(const Duration(seconds: 2));
            try {
              final r = await c.runJavaScriptReturningResult(_jsFb);
              var t = r.toString();
              if (t.startsWith('"')) t = jsonDecode(t) as String;
              final l = (jsonDecode(t) as List)
                  .map((e) => Notice('${(e as Map)['t']}', '${e['u']}'))
                  .toList();
              if (l.isNotEmpty) {
                if (!done.isCompleted) done.complete(l);
                return;
              }
            } catch (_) {}
          }
          if (!done.isCompleted) done.complete(const <Notice>[]);
        },
      ));
      await c.loadRequest(Uri.parse(url));
      return await done.future
          .timeout(const Duration(seconds: 60), onTimeout: () => const <Notice>[]);
    } catch (_) {
      return const [];
    }
  }

  // BOESL Facebook পেজের পোস্ট আলাদা বক্সে আনার চেষ্টা (তিনভাবে)।
  // Facebook পাবলিকভাবে দেখতে দিলে পোস্ট আসবে; না দিলে বক্সে চাপ দিলে পেজ খুলবে।

  static List<Notice> _fbClean(List<Notice> list) {
    final out = <Notice>[];
    final seen = <String>{};
    for (final n in list) {
      var t = n.title.replaceAll(RegExp(r'https?://\S+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      final bn = RegExp(r'[\u0980-\u09FF]').allMatches(t).length;
      if (bn < 10) continue;
      if (RegExp(r'mobile|number or|email|password|log in|forgot|create account|sign up', caseSensitive: false).hasMatch(t)) continue;
      if (t.length > 180) t = t.substring(0, 180);
      if (seen.add(t)) out.add(Notice(t, n.url, n.img));
    }
    return out;
  }

  static Future<List<Notice>> _fbFromRepo() async {
    try {
      final r = await http
          .get(Uri.parse(
              'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/facebook.json?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return [];
      final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      final raw = m['posts'];
      if (raw is! List) return [];
      return _fbClean([
        for (final e in raw)
          Notice('${(e as Map)['t']}',
              '${e['u'] ?? 'https://www.facebook.com/boesl.gov.bd'}',
              '${e['img'] ?? ''}')
      ]);
    } catch (_) {
      return [];
    }
  }

  static Future<List<Notice>> _viaFacebook() async {
    const urls = [
      'https://www.facebook.com/plugins/page.php?href=https%3A%2F%2Fwww.facebook.com%2Fboesl.gov.bd&tabs=timeline&width=500&height=1400&small_header=false&adapt_container_width=true&hide_cover=false&show_facepile=false',
      'https://www.facebook.com/boesl.gov.bd',
      'https://mbasic.facebook.com/boesl.gov.bd',
    ];
    for (final u in urls) {
      final l = await _scrapeFb(u);
      if (l.isNotEmpty) return l;
    }
    return const [];
  }

  static bool _loadedCache = false;
  static bool _busy = false;
  static DateTime? _lastTry;

  static Future<File> _file() async {
    final d = await getApplicationDocumentsDirectory();
    return File('${d.path}/boesl_notices2.json');
  }

  static Future<void> _readCache() async {
    if (_loadedCache) return;
    _loadedCache = true;
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final m = jsonDecode(await f.readAsString()) as Map;
      for (final s in sources) {
        final raw = m[s.key];
        if (raw is List) {
          final l = raw
              .map((e) => Notice('${(e as Map)['t']}', '${e['u']}'))
              .toList();
          final cl = _onlyNotices(l);
          if (cl.isNotEmpty) lists[s.key]!.value = cl;
        }
      }
      final fbRaw = m['facebook'];
      if (fbRaw is List && fbRaw.isNotEmpty) {
        facebook.value = _fbClean(fbRaw
            .map((e) => Notice(
                '${(e as Map)['t']}', '${e['u']}', '${e['img'] ?? ''}'))
            .toList());
      }
      final ts = int.tryParse('${m['ts']}');
      if (ts != null) _lastTry = DateTime.fromMillisecondsSinceEpoch(ts);
      _mergeCombined();
    } catch (_) {}
  }

  // GitHub-এর data/notices.json (Actions নিজে আপডেট করে) থেকে পড়ে
  static Future<bool> _fromRepo() async {
    try {
      final r = await http
          .get(Uri.parse('$rawUrl?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return false;
      final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      final boxes = m['boxes'];
      if (boxes is! Map) return false;
      var any = false;
      for (final s in sources) {
        final raw = boxes[s.key];
        if (raw is List && raw.isNotEmpty) {
          final cl = _onlyNotices([
            for (final e in raw) Notice('${(e as Map)['t']}', '${e['u']}')
          ]);
          if (cl.isEmpty) continue;
          lists[s.key]!.value = cl;
          any = true;
        }
      }
      return any;
    } catch (_) {
      return false;
    }
  }

  static Future<void> ensure({bool force = false}) async {
    await _readCache();
    if (_busy) return;
    final lt = _lastTry;
    if (!force && lt != null && DateTime.now().difference(lt) < _every) return;
    _busy = true;
    try {
      var any = await _fromRepo();
      // GitHub-এর তালিকা ছোট (৫টির কম) হলে সরাসরি সাইট থেকেও আনে
      if (any && lists.values.any((v) => v.value.length < 5)) {
        for (final s in sources) {
          final hm = s.key == 'news';
          var l = await _viaWebView(s.url, home: hm);
          if (l.isEmpty && !hm) l = await _fetch(s.url);
          l = _onlyNotices(l);
          if (l.length > lists[s.key]!.value.length) lists[s.key]!.value = l;
        }
      }
      if (!any) {
        // লুকানো ব্রাউজারে পাতা খুলে পড়া (জাভাস্ক্রিপ্টে তৈরি পাতাও পড়া যায়)
        for (final s in sources) {
          final hm = s.key == 'news';
          var l = await _viaWebView(s.url, home: hm);
          if (l.isEmpty && !hm) l = await _fetch(s.url);
          l = _onlyNotices(l);
          if (l.isNotEmpty) {
            lists[s.key]!.value = l;
            any = true;
          }
        }
      }
      var fbAny = false;
      try {
        var fb = await _fbFromRepo();
        if (fb.isEmpty) fb = _fbClean(await _viaFacebook());
        if (fb.isNotEmpty) {
          facebook.value = fb;
          fbAny = true;
        }
      } catch (_) {}
      if (any || fbAny) {
        final f = await _file();
        await f.writeAsString(jsonEncode({
          'ts': DateTime.now().millisecondsSinceEpoch,
          for (final s in sources)
            s.key: [
              for (final n in lists[s.key]!.value) {'t': n.title, 'u': n.url}
            ],
          'facebook': [
            for (final n in facebook.value)
              {'t': n.title, 'u': n.url, if (n.img.isNotEmpty) 'img': n.img}
          ],
        }));
        _lastTry = DateTime.now();
      }
      _mergeCombined();
      failed.value = lists.values.every((v) => v.value.isEmpty);
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  // সেটিংসের "নোটিশ পরীক্ষা" বাটনের জন্য: কী আসছে তার রিপোর্ট
  static Future<String> diagnose() async {
    final b = StringBuffer();
    b.writeln('● GitHub তালিকা: ${await _fromRepo() ? "পাওয়া গেছে" : "পাওয়া যায়নি"}\n');
    for (final s in sources) {
      b.writeln('● ${s.label}\n${s.url}');
      try {
        final r = await http.get(Uri.parse(s.url), headers: _headers)
            .timeout(const Duration(seconds: 15));
        final body = utf8.decode(r.bodyBytes, allowMalformed: true);
        final l = parse(body, Uri.parse(s.url));
        b.writeln('স্ট্যাটাস ${r.statusCode}, আকার ${body.length}, পাওয়া ${l.length}টি');
        for (final n in l.take(3)) {
          b.writeln('  - ${n.title}');
        }
        if (l.isEmpty) {
          final t = body.replaceAll(RegExp(r'\s+'), ' ');
          b.writeln('শুরুর অংশ: ${t.substring(0, t.length > 350 ? 350 : t.length)}');
        }
      } catch (e) {
        b.writeln('ব্যর্থ: $e');
      }
      b.writeln();
    }
    return b.toString();
  }

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120 Mobile Safari/537.36',
    'Accept-Language': 'bn,en;q=0.8',
  };

  static String _clean(String s) {
    var t = s.replaceAll(RegExp(r'<[^>]*>'), ' ');
    t = t
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    t = t.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final c = int.tryParse(m.group(1)!);
      return c == null ? '' : String.fromCharCode(c);
    });
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static const Set<String> _skip = {
    'সকল', 'সব', 'বিস্তারিত', 'আরও', 'আরো', 'সকল নোটিশ দেখুন', 'হোম', 'Home',
    'আরও দেখুন', 'বিস্তারিত দেখুন', 'Read More', 'more',
  };

  static void _walk(dynamic d, Uri base, List<Notice> out) {
    if (d is List) {
      for (final e in d) {
        _walk(e, base, out);
      }
    } else if (d is Map) {
      String? title;
      String? link;
      for (final k in const ['title', 'subject', 'heading', 'name', 'title_bn']) {
        final v = d[k];
        if (v is String && v.trim().length > 6) {
          title = _clean(v);
          break;
        }
      }
      for (final k in const ['url', 'link', 'href', 'file', 'slug']) {
        final v = d[k];
        if (v is String && v.isNotEmpty) {
          link = v;
          break;
        }
      }
      if (title != null) {
        out.add(Notice(title, base.resolve(link ?? base.toString()).toString()));
      }
      for (final v in d.values) {
        if (v is List || v is Map) _walk(v, base, out);
      }
    }
  }

  static List<Notice> parse(String body, Uri base) {
    final out = <Notice>[];
    final tb = body.trimLeft();
    if (tb.startsWith('{') || tb.startsWith('[')) {
      try {
        _walk(jsonDecode(tb), base, out);
      } catch (_) {}
      if (out.isNotEmpty) return _dedupe(out);
    }
    final re = RegExp(r'<a\b[^>]*?href\s*=\s*["\x27]([^"\x27]+)["\x27][^>]*>(.*?)</a>',
        caseSensitive: false, dotAll: true);
    final all = <Notice>[];
    final likely = <Notice>[];
    for (final m in re.allMatches(body)) {
      final href = m.group(1)!.trim();
      if (href.startsWith('#') ||
          href.startsWith('javascript') ||
          href.startsWith('mailto') ||
          href.startsWith('tel')) {
        continue;
      }
      final t = _clean(m.group(2)!);
      if (t.length < 12 || _skip.contains(t)) continue;
      final n = Notice(t, base.resolve(href).toString());
      all.add(n);
      if (RegExp(r'news|notice|detail|view|id=|/\d{2,}', caseSensitive: false)
          .hasMatch(href)) {
        likely.add(n);
      }
    }
    var res = likely.length >= 3 ? likely : all;
    if (res.isEmpty) {
      final li = RegExp(r'<li\b[^>]*>(.*?)</li>', caseSensitive: false, dotAll: true);
      for (final m in li.allMatches(body)) {
        final t = _clean(m.group(1)!);
        if (t.length >= 15 && !_skip.contains(t)) res.add(Notice(t, base.toString()));
      }
    }
    return _dedupe(res);
  }

  // শুধু "স্ক্রিন রিডার ডাউনলোড করুন" নোটিশটি বাদ
  static List<Notice> _onlyNotices(List<Notice> l) {
    return [
      for (final n in l)
        if (!n.title.contains('স্ক্রিন রিডার') &&
            !n.title.contains('কন্টেন্টে চলে যান') &&
            n.title.trim() != 'বাংলাদেশ তথ্য বাতায়ন' &&
            !(n.title.startsWith('বাংলাদেশ ওভারসিস এমপ্লয়মেন্ট') &&
                n.title.length < 70))
          n
    ];
  }

  static List<Notice> _dedupe(List<Notice> l) {
    final seen = <String>{};
    final out = <Notice>[];
    for (final n in l) {
      if (!seen.add(n.title)) continue;
      out.add(n);
      if (out.length >= 20) break;
    }
    return out;
  }

  // হোম পাতার "সর্বশেষ খবর" তালিকা (সাইটে যেটা ওপর-নিচ ঘোরে)
  static const String _jsHome = r'''(function(){var out=[],seen={},base='https://boesl.gov.bd/';function nt(e){return (e.textContent||'').replace(/\s+/g,' ').trim()}var all=[];document.querySelectorAll('body *').forEach(function(e){var t=nt(e);if(t.indexOf('সর্বশেষ খবর')>=0&&t.length<=24)all.push(e)});var cands=all.filter(function(e){return !all.some(function(o){return o!==e&&e.contains(o)})});for(var k=0;k<cands.length;k++){var e=cands[k];if(e.closest('nav,footer,[class*="menu"],[class*="nav"],[id*="menu"],[id*="nav"]'))continue;var box=e;for(var i=0;i<8&&box.parentElement;i++){box=box.parentElement;var as=box.querySelectorAll('a[href]');var ok=false;if(as.length>=3&&as.length<=80){as.forEach(function(a){var t=nt(a),h=a.href;if(t.length<8||t=='সকল'||t.indexOf('সকল নোটিশ')>=0||h.indexOf('javascript')==0||seen[t])return;seen[t]=1;out.push({t:t,u:h})});ok=out.length>=3}if(!ok){var lis=box.querySelectorAll('li');if(lis.length>=3&&lis.length<=80){out=[];seen={};lis.forEach(function(l){var t=nt(l);if(t.length<8||seen[t])return;seen[t]=1;var a=l.querySelector('a[href]');out.push({t:t,u:a?a.href:base})});ok=out.length>=3}}if(ok)break;out=[];seen={}}if(out.length)break}return out})()''';

  static const String _js = r'''(function(){var skip=['সকল','সব','বিস্তারিত','আরও','আরো','হোম'];var items=[],loose=[],seen={};document.querySelectorAll('a[href]').forEach(function(a){var t=(a.innerText||a.textContent||'').replace(/\s+/g,' ').trim();var h=a.href;if(!t||h.indexOf('javascript')==0||h.slice(-1)=='#')return;if(t.length<12||skip.indexOf(t)>=0||seen[t])return;seen[t]=1;var bad=a.closest('nav,header,footer,aside,[class*="menu"],[class*="nav"],[id*="menu"],[id*="nav"],[class*="footer"],[class*="breadcrumb"]');loose.push({t:t,u:h});if(!bad)items.push({t:t,u:h});});var r=items.length?items:loose;return JSON.stringify(r.slice(0,20));})()''';

  static Future<List<Notice>> _viaWebView(String page, {bool home = false}) async {
    final done = Completer<List<Notice>>();
    try {
      late final WebViewController c;
      c = WebViewController();
      await c.setJavaScriptMode(JavaScriptMode.unrestricted);
      await c.setNavigationDelegate(NavigationDelegate(onPageFinished: (_) async {
        await Future<void>.delayed(Duration(seconds: home ? 6 : 3));
        try {
          final r = await c.runJavaScriptReturningResult(
              home ? 'JSON.stringify(' + _jsHome + ')' : _js);
          var t = r.toString();
          if (t.startsWith('"')) t = jsonDecode(t) as String;
          final l = (jsonDecode(t) as List)
              .map((e) => Notice('${(e as Map)['t']}', '${e['u']}'))
              .toList();
          if (!done.isCompleted) done.complete(l);
        } catch (_) {
          if (!done.isCompleted) done.complete(const <Notice>[]);
        }
      }));
      await c.loadRequest(Uri.parse(page));
      return await done.future
          .timeout(const Duration(seconds: 35), onTimeout: () => const <Notice>[]);
    } catch (_) {
      return const [];
    }
  }

  static Future<List<Notice>> _fetch(String page) async {
    try {
      final r = await http
          .get(Uri.parse(page), headers: _headers)
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return const [];
      return parse(utf8.decode(r.bodyBytes, allowMalformed: true), Uri.parse(page));
    } catch (_) {
      return const [];
    }
  }
}

// চিকন এক লাইনের বাক্স: লেখা ডান থেকে বামে চলে; শেষ হলে পরের নোটিশ নিচ থেকে ওপরে ওঠে
class NewsBox extends StatefulWidget {
  final NewsSource source;
  final Color accent;
  final bool combined;
  const NewsBox(
      {super.key,
      required this.source,
      required this.accent,
      this.combined = false});
  @override
  State<NewsBox> createState() => _NewsBoxState();
}

class _NewsBoxState extends State<NewsBox> {
  int idx = 0;
  int round = 0;
  int fbPage = 0;
  PageController? fbCtrl;
  Timer? fbTimer;
  late final ValueNotifier<List<Notice>> data = widget.combined
      ? BoeslNotices.combined
      : widget.source.key == 'facebook'
          ? BoeslNotices.facebook
          : BoeslNotices.lists[widget.source.key]!;

  @override
  void initState() {
    super.initState();
    data.addListener(_changed);
    BoeslNotices.failed.addListener(_changed);
    BoeslNotices.ensure();
    BoeslNotices.startAuto();
    if (widget.source.key == 'facebook') {
      fbCtrl = PageController();
      fbTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        final n = data.value.length;
        if (!mounted || n < 2 || fbCtrl == null || !fbCtrl!.hasClients) {
          return;
        }
        fbCtrl!.animateToPage((fbPage + 1) % n,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeInOut);
      });
    }
  }

  void _changed() {
    if (mounted) {
      setState(() {
        idx = 0;
        round++;
      });
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() {
      final n = data.value.length;
      if (n > 0) idx = (idx + 1) % n;
      round++;
    });
  }

  @override
  void dispose() {
    fbTimer?.cancel();
    fbCtrl?.dispose();
    data.removeListener(_changed);
    BoeslNotices.failed.removeListener(_changed);
    super.dispose();
  }

  Future<void> open(String u) async {
    try {
      await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // ফেসবুক বক্স: নতুন কার্ড স্টাইল (ডিফল্ট) বা আগের স্ক্রলিং লেখা (ব্যাকআপ)
    if (widget.source.key == 'facebook') {
      return ValueListenableBuilder<bool>(
        valueListenable: AppSettings.fbOldStyle,
        builder: (c, old, _) => old ? _ticker(context) : _cards(context),
      );
    }
    return _ticker(context);
  }

  Widget _styleToggle(bool old) => GestureDetector(
        onTap: () => AppSettings.setFbOldStyle(!old),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: widget.accent.withOpacity(0.15),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: widget.accent.withOpacity(0.5)),
          ),
          child: Text(old ? 'নতুন স্টাইল' : 'আগের স্টাইল',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _thumb(Notice n) {
    if (n.img.isNotEmpty) {
      return Image.network(
        n.img,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _thumbPlaceholder(),
      );
    }
    return _thumbPlaceholder();
  }

  Widget _thumbPlaceholder() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1877F2), Color(0xFF0D47A1)],
          ),
        ),
        child: const Center(
          child: Icon(Icons.facebook, color: Colors.white, size: 34),
        ),
      );

  // ফেসবুক নোটিশ: মিনি থাম্বনেইলসহ অটো-স্লাইডিং ক্যারোসেল
  Widget _cards(BuildContext context) {
    final l = data.value;
    final cartoon = isCartoon(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cartoon ? 24 : 14),
        border: Border.all(
            color: widget.accent.withOpacity(cartoon ? 0.75 : 0.55),
            width: cartoon ? 1.8 : 1),
        color: cartoon
            ? Color.alphaBlend(
                widget.accent.withOpacity(isDark(context) ? 0.26 : 0.14),
                palOf(context).card)
            : widget.accent.withOpacity(0.08),
        boxShadow: cartoon ? softShadow(context) : null,
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: widget.accent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child:
                    const Icon(Icons.facebook, size: 17, color: Colors.white),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('BOESL ফেসবুক পেজ',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              ),
              _styleToggle(false),
            ],
          ),
          const SizedBox(height: 8),
          if (l.isEmpty)
            GestureDetector(
              onTap: () => open(widget.source.url),
              child: const Text('ফেসবুক পোস্ট লোড হচ্ছে… পেজ খুলতে চাপুন',
                  style: TextStyle(fontSize: 13.5)),
            )
          else ...[
            SizedBox(
              height: 76,
              child: PageView.builder(
                controller: fbCtrl,
                itemCount: l.length,
                onPageChanged: (i) => setState(() => fbPage = i),
                itemBuilder: (c, i) {
                  final n = l[i];
                  return GestureDetector(
                    onTap: () => open(n.url),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: widget.accent.withOpacity(0.35)),
                      ),
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: SizedBox(
                                width: 60, height: 60, child: _thumb(n)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(n.title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    height: 1.25)),
                          ),
                          const Icon(Icons.chevron_right, size: 18),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < l.length; i++)
                  Container(
                    width: i == fbPage ? 14 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: widget.accent
                          .withOpacity(i == fbPage ? 0.95 : 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _ticker(BuildContext context) {
    final l = data.value;
    final empty = l.isEmpty;
    final Notice n = empty
        ? Notice(
            widget.source.key == 'facebook'
                ? 'ফেসবুক পোস্ট লোড হচ্ছে… পেজ খুলতে চাপুন'
                : BoeslNotices.failed.value
                    ? 'এখন আনা যায়নি — সাইট খুলতে চাপুন'
                    : 'লোড হচ্ছে…',
            widget.source.url)
        : l[idx % l.length];
    final cur = ValueKey<String>('${widget.source.key}-$idx-$round-${l.length}');
    final cartoon = isCartoon(context);
    return GestureDetector(
      onTap: () => open(n.url),
      child: Container(
        height: cartoon ? 48 : 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(cartoon ? 999 : 14),
          border: Border.all(
              color: widget.accent.withOpacity(cartoon ? 0.75 : 0.55),
              width: cartoon ? 1.8 : 1),
          color: cartoon
              ? Color.alphaBlend(
                  widget.accent.withOpacity(isDark(context) ? 0.26 : 0.14),
                  palOf(context).card)
              : widget.accent.withOpacity(0.08),
          boxShadow: cartoon ? softShadow(context) : null,
        ),
        child: Row(
          children: [
            Semantics(
              label: widget.source.label,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: widget.accent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  widget.source.key == 'facebook'
                      ? Icons.facebook
                      : Icons.campaign_rounded,
                  size: 17,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  transitionBuilder: (child, anim) {
                    final incoming = child.key == cur;
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: incoming ? const Offset(0, 1) : const Offset(0, -1),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    );
                  },
                  child: _Line(
                    key: cur,
                    text: n.title,
                    onDone: empty ? null : _next,
                  ),
                ),
              ),
            ),
            if (widget.source.key == 'facebook') ...[
              const SizedBox(width: 8),
              _styleToggle(true),
            ],
          ],
        ),
      ),
    );
  }
}

// একটি লাইন: ছোট হলে স্থির থাকে, বড় হলে ডান থেকে বামে চলে, তারপর onDone
class _Line extends StatefulWidget {
  final String text;
  final VoidCallback? onDone;
  const _Line({super.key, required this.text, this.onDone});
  @override
  State<_Line> createState() => _LineState();
}

class _LineState extends State<_Line> with SingleTickerProviderStateMixin {
  static const style = TextStyle(fontSize: 13.5);
  late final AnimationController ctl = AnimationController(vsync: this);
  bool started = false;
  bool dead = false;

  @override
  void dispose() {
    dead = true;
    ctl.dispose();
    super.dispose();
  }

  Future<void> run(double overflow) async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (dead) return;
    if (overflow > 0) {
      final ms = (overflow / 45 * 1000).round().clamp(2000, 60000);
      try {
        await ctl.animateTo(1,
            duration: Duration(milliseconds: ms), curve: Curves.linear);
      } catch (_) {
        return;
      }
      if (dead) return;
      await Future.delayed(const Duration(milliseconds: 1000));
    } else {
      await Future.delayed(const Duration(milliseconds: 1800));
    }
    if (dead) return;
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final tp = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();
      final over = tp.width - c.maxWidth;
      if (!started && widget.onDone != null) {
        started = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!dead) run(over);
        });
      }
      return Align(
        alignment: Alignment.centerLeft,
        child: AnimatedBuilder(
          animation: ctl,
          builder: (context, _) => Transform.translate(
            offset: Offset(over > 0 ? -over * ctl.value : 0, 0),
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              child: Text(widget.text,
                  maxLines: 1, softWrap: false, style: style),
            ),
          ),
        ),
      );
    });
  }
}
