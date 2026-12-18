import 'dart:convert';
import 'dart:io';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'vocab.dart';

// শব্দের ছবি: প্রথমে বাংলা অর্থ (bn.wikipedia), তারপর ইংরেজি অর্থ
// (Pixabay 2D/ভেক্টর, না পেলে en.wikipedia)। পেলে ফোনে জমা থাকে।
class WordImg {
  static Directory? _dir;
  static Future<void> _last = Future<void>.value();
  static const Map<String, String> _ua = {
    'User-Agent': 'KLearnStudio/1.0 (Flutter learning app)'
  };

  static Future<Directory> dir() async {
    final d = _dir;
    if (d != null) return d;
    final base = await getApplicationDocumentsDirectory();
    final t = Directory('${base.path}/thumbs');
    if (!await t.exists()) await t.create(recursive: true);
    _dir = t;
    return t;
  }

  static Future<File> fileOf(int id) async =>
      File('${(await dir()).path}/${id}_hq.jpg');

  static Future<File?> cached(int id) async {
    final f = await fileOf(id);
    return await f.exists() ? f : null;
  }


  // শব্দের ছবি ডাটাবেস id দিয়ে নয়, কোরিয়ান শব্দ + বাংলা অর্থের
  // স্থির hash দিয়ে মেলানো হয়। পুরনো/নতুন ইনস্টলে id-এর ক্রম
  // আলাদা হলেও ছবি ভুল শব্দে যাবে না।
  static String wordHash(String ko, String bn) {
    final data = utf8.encode('$ko\u0000$bn');
    var fnv = 2166136261;
    var jenkins = 0;
    for (final b in data) {
      fnv ^= b;
      fnv = (fnv * 16777619) & 0xffffffff;
      jenkins = (jenkins + b) & 0xffffffff;
      jenkins = (jenkins + (jenkins << 10)) & 0xffffffff;
      jenkins ^= jenkins >> 6;
    }
    jenkins = (jenkins + (jenkins << 3)) & 0xffffffff;
    jenkins ^= jenkins >> 11;
    jenkins = (jenkins + (jenkins << 15)) & 0xffffffff;
    return fnv.toRadixString(16).padLeft(8, '0') +
        jenkins.toRadixString(16).padLeft(8, '0');
  }

  static const Map<String, int> _bundledByHash = {
    '43d6b75bef8038ea': 1,
    '89072a25e10f20af': 2,
    '4191d88bb25eddf4': 3,
    '546bcff817ddadc8': 4,
    '4e4e85ff20ea76fc': 5,
    '290c823023e9d3ee': 6,
    '87f966c27bb48d58': 7,
    '6611ae2d8464bdcd': 8,
    'c63d4b4df140d7e0': 9,
    'e09988806817a651': 10,
    '7506fc20a20bfd99': 11,
    '7853f9d9cdb70bcf': 12,
    'd01ff82a8e9c8594': 13,
    '33fdfa3406a85a2c': 14,
    '8e3d0f6181a92f97': 15,
    '3be98eb08146a860': 16,
    'ad9f3bd07a01d1c2': 17,
    '6004793a8149754c': 18,
    'd5d9625215b169a3': 19,
    'a3427fafc3ede41c': 20,
    'fa48948a7f86c4b1': 21,
    'e71d15b204285820': 22,
    'dc526e0a0cc3ec7c': 23,
    'c03cbdab8211be7f': 24,
    'd096a5903c2c548f': 25,
    '28c8153c8706e3a8': 26,
    'f5192c04e519ef01': 27,
    '3ca9725cc1fcd650': 28,
    '0ce86e85b6e2e21e': 29,
    '4981f3e78cb5e2f1': 30,
    '34e3d57b32ed235e': 31,
    'b4afde7707c4774c': 32,
    'f081038eaafd7089': 33,
    '06840e9a7798ff7e': 34,
    '367d9155b128f8d7': 35,
    '7c3bf9bfb0ea6ada': 36,
    '0730c07be7434f11': 37,
    'b18d5c2885d76e42': 38,
    'a914b39a14eea62d': 39,
    '703590b62b556f67': 40,
    'f987fd7f7c19960b': 41,
    'dd295245f5927c3a': 42,
    'db494060e66349bf': 43,
    '44f453ddea38c471': 44,
    'aef8f5b4fb767521': 45,
    '9e651c2c4efe5b25': 46,
    '637792945676f7da': 47,
    '1dc138b9a5d519b9': 48,
    '11a7ecc1ef81f45a': 49,
    'c40c900ed9372711': 50,
    '8f1f6758e405df30': 51,
    'a8f405491023e8d8': 52,
    '1cba9a28f0429bf4': 53,
    'cf93afeb571df8e4': 54,
    '17f3877b2cf601d1': 55,
    '48a1a29d88db65ba': 56,
    '3b6a71f318cc2b98': 57,
    '891d6e7af2c28bd3': 58,
    '0778a853700601b0': 59,
    '9954615506470878': 60,
    'ed4bc3c719a80b03': 61,
    'f3e6ef9b8b189e1c': 62,
    'a0096e0e7b1cdf10': 63,
    '48acfe61672a2aa2': 64,
    '36c2fd2bf845591e': 65,
    '098ccab21fe707cb': 66,
    '7afa7dbf069fba01': 67,
    '50fb014cea48f4b9': 68,
    '7c9e9fdd70ceea80': 69,
    '2419acc962c6d679': 70,
    '606987b6903bab04': 71,
    'ff8c4d74b290a30a': 72,
    '67ede60284b6f679': 73,
    'c6b5b2fc6b15662e': 74,
    '361a5fd766e4e5ae': 75,
    '1b8bac916ae70872': 76,
    '62be2a727214b939': 77,
    '12fb143c7d6ce427': 78,
    '7cfe6f9081806552': 79,
    '9bb43d32e13bab38': 80,
    'b589c97385d9e9e9': 81,
    '94b6e30a0c96e6f6': 82,
    'de4f7041158c0a39': 83,
    '69fbb05ed662b682': 84,
    'b6cf9425b65e266d': 85,
    '72ccfa5e8e817397': 86,
    '5048c927296a6609': 87,
    '20e50f5b262b325c': 88,
    'd79f8a66daba6e3f': 89,
    '45a4cf33d4af6933': 90,
    'a7485567e00e2b6e': 91,
    'c80e24680d6f6d35': 92,
    '208295a2d0761ea6': 93,
    'c4192e28a8d83f09': 94,
    'befb02bf270e3029': 95,
    '4900ea62e6ea6e15': 96,
    '9cb97b547d3257f2': 97,
    'a97c99185378220b': 98,
    '75c7b153c067cf82': 99,
    '37fb582f2468cd3a': 100,
    'f748bac38230560d': 101,
    'c93dbbb6d4e61ecc': 102,
    '31477a22d2412d2e': 103,
    'f2dd7eb6e722f1cd': 104,
    'b782a66844bf08e1': 105,
    '5d327a50cdfb0359': 106,
    '22ad50903ce01d25': 107,
    '0aba2b72ac9e3293': 108,
    '3e3e0132dcd10524': 109,
    '9f70a4d3713e7414': 110,
  };

  static String banglaTerm(String s) {
    final t = s.replaceAll(RegExp(r'\([^)]*\)|（[^）]*）'), ' ');
    return t.split(RegExp(r'[,;/।\n]')).first.trim();
  }

  static String englishTerm(String s) {
    var t = s.replaceAll(RegExp(r'\([^)]*\)'), ' ');
    t = t.split(RegExp(r'[,;/\n]')).first.trim().toLowerCase();
    for (final p in const ['to ', 'a ', 'an ', 'the ']) {
      if (t.startsWith(p)) t = t.substring(p.length);
    }
    return t.trim();
  }

  // ছবি আছে কি না দেখে, না থাকলে লাইনে দাঁড়িয়ে খোঁজে (একটার পর একটা)
  static Map<String, dynamic>? _serverImgs;
  static Set<String> _serverHashes = <String>{};
  static String _serverBase = '';
  static int _serverRev = -1;
  static Future<void>? _serverLoading;

  // সার্ভার থেকে কার্টুন ছবি বসানোর ব্যবস্থা: data/word-images.json-এ
  // {rev, images: {শব্দ-id: ছবির URL}} দিলেই আপডেট ছাড়া অটোমেটিক
  // বদলে যাবে (নিজের বাছা manual ছবি ছোঁয়া হবে না)।
  // সব কার্ড একই ডাউনলোডের জন্য অপেক্ষা করে — আগে প্রথম কার্ড ছাড়া
  // বাকিগুলো তালিকা আসার আগেই এগিয়ে যেত, তাই ছবি বসত না।
  static Future<void> _loadServerImgs(Directory d) {
    if (_serverRev >= 0) return Future<void>.value();
    return _serverLoading ??= () async {
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final r = await http
              .get(Uri.parse(
                  'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/word-images.json?t=${DateTime.now().millisecondsSinceEpoch}'))
              .timeout(const Duration(seconds: 15));
          if (r.statusCode == 200) {
            final j = jsonDecode(r.body) as Map;
            _serverRev = (j['rev'] as num?)?.toInt() ?? 0;
            final imgs = j['images'];
            if (imgs is Map) {
              _serverImgs = imgs.map((k, v) => MapEntry('$k', v));
            }
            _serverBase = (j['base'] ?? '').toString();
            final hashes = j['hashes'];
            if (hashes is List) {
              _serverHashes = hashes.map((e) => '$e').toSet();
            }
            return;
          }
        } catch (_) {}
        await Future.delayed(Duration(seconds: 1 + attempt * 2));
      }
      _serverLoading = null; // ব্যর্থ হলে পরেরবার আবার চেষ্টা হবে
    }();
  }

  // সার্ভারের ছবি: ডেভেলপারের সংশোধন (images[hash]) সবার ওপরে,
  // তারপর কার্টুন তালিকা (base+hashes), তারপর পুরনো id-ভিত্তিক।
  // images[hash]=='none' হলে blocked=true (ছবি দেখানো হবে না)।
  // quick=true হলে তালিকার জন্য অল্প অপেক্ষা (বান্ডল ছবি আছে বলে)।
  static Future<(File?, bool)> _serverImage(Word w, int id, Directory d,
      File f,
      {bool quick = false}) async {
    try {
      if (await File('${d.path}/${id}_hq.manual').exists()) {
        return (null, false);
      }
      if (quick && _serverRev < 0) {
        await _loadServerImgs(d)
            .timeout(const Duration(seconds: 3), onTimeout: () {});
      } else {
        await _loadServerImgs(d);
      }
      if (_serverRev < 0) return (null, false); // তালিকা আসেনি
      final hash = wordHash(w.ko, w.bn);
      final corr = _serverImgs?[hash]?.toString() ?? '';
      final mark = File('${d.path}/${id}_hq.srv');
      if (corr == 'none') {
        await _rm(f.path);
        await mark.writeAsString('$_serverRev|none');
        imageCache.clear();
        imageCache.clearLiveImages();
        return (null, true);
      }
      final url = corr.isNotEmpty
          ? corr
          : ((_serverBase.isNotEmpty && _serverHashes.contains(hash))
              ? '$_serverBase$hash.webp.b64'
              : (_serverImgs?['$id']?.toString() ?? ''));
      if (url.isEmpty) {
        // সার্ভারে আর ছবি নেই (সংশোধন উঠে গেছে) — পুরনো ক্যাশও উঠবে
        if (await mark.exists()) {
          await _rm(f.path);
          await _rm(mark.path);
          imageCache.clear();
          imageCache.clearLiveImages();
        }
        return (null, false);
      }
      final cur = await mark.exists() ? await mark.readAsString() : '';
      if (cur == '$_serverRev|$url' && await f.exists()) return (f, false);
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final r = await http
              .get(Uri.parse(url), headers: _ua)
              .timeout(const Duration(seconds: 25));
          if (r.statusCode != 200) continue;
          final bytes = url.endsWith('.b64')
              ? base64Decode(r.body.replaceAll(RegExp(r'\s'), ''))
              : r.bodyBytes;
          final isJpeg = bytes.length > 2000 &&
              bytes[0] == 0xFF &&
              bytes[1] == 0xD8;
          final isWebp = bytes.length > 2000 &&
              bytes[0] == 0x52 && // R
              bytes[1] == 0x49 && // I
              bytes[2] == 0x46 && // F
              bytes[3] == 0x46 && // F
              bytes[8] == 0x57 && // W
              bytes[9] == 0x45 && // E
              bytes[10] == 0x42 && // B
              bytes[11] == 0x50; // P
          if (!isJpeg && !isWebp) {
            continue;
          }
          final tmp = File('${f.path}.part');
          await tmp.writeAsBytes(bytes, flush: true);
          await tmp.rename(f.path);
          await mark.writeAsString('$_serverRev|$url');
          await _rm('${d.path}/${id}_hq.none');
          imageCache.clear();
          imageCache.clearLiveImages();
          return (f, false);
        } catch (_) {}
        await Future.delayed(Duration(seconds: 1 + attempt * 2));
      }
      // সার্ভারে ছবি আছে কিন্তু নামানো যায়নি — পুরনো ছবি থাকলে সেটাই,
      // না থাকলে null (ভুল করে 'ছবি নেই' চিহ্ন বসানো হয় না)
      return (await f.exists() ? f : null, false);
    } catch (_) {
      return (null, false);
    }
  }

  static Future<File?> fetch(Word w, {bool Function()? alive}) async {
    final id = w.id;
    if (id == null) return null;
    final d = await dir();
    final f = File('${d.path}/${id}_hq.jpg');
    final manual = await File('${d.path}/${id}_hq.manual').exists();
    // নিজে সরিয়ে রাখা ছবি আবার আসবে না (বান্ডল ছবিও নয়)
    if (!manual && await File('${d.path}/${id}_hq.none').exists()) {
      return null;
    }
    if (!manual) {
      // ডেভেলপারের সংশোধিত ছবি বান্ডল ছবির ওপরেও বসবে; বান্ডল
      // থাকলে সার্ভার-তালিকার জন্য অল্পই অপেক্ষা, অফলাইনে আটকাবে না
      final bundledId = _bundledByHash[wordHash(w.ko, w.bn)];
      final (srv, blocked) =
          await _serverImage(w, id, d, f, quick: bundledId != null);
      if (blocked) return null;
      if (srv != null) return srv;
      // v2.0.0: প্রথম ১১০ শব্দের কার্টুন ছবি অ্যাপের ভিতরেই বসানো —
      // ইনস্টল করলেই দেখা যাবে, সার্ভার থেকে নামার অপেক্ষা নয়।
      if (bundledId != null) {
        try {
          final data = await rootBundle
              .loadString('assets/word-img/w$bundledId.jpg.b64');
          final bytes = base64Decode(data.replaceAll(RegExp(r'\s'), ''));
          if (bytes.length > 2000 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
            final mark = File('${d.path}/${id}_hq.srv');
            final cur = await mark.exists() ? await mark.readAsString() : '';
            if (cur != 'bundled-v200' || !await f.exists()) {
              final tmp = File('${f.path}.part');
              await tmp.writeAsBytes(bytes, flush: true);
              await tmp.rename(f.path);
              await mark.writeAsString('bundled-v200');
              imageCache.clear();
              imageCache.clearLiveImages();
            }
            return f;
          }
        } catch (_) {}
      }
    }
    if (await f.exists()) return f;
    if (await File('${d.path}/${id}_hq.none').exists()) return null;
    final job = _last.then<File?>((_) async {
      if (alive != null && !alive()) return null;
      try {
        return await _net(w, d, id, f);
      } catch (_) {
        return null;
      }
    });
    _last = job.then<void>(
        (_) => Future<void>.delayed(const Duration(milliseconds: 250)));
    return job;
  }

  static Future<File?> _net(Word w, Directory d, int id, File out) async {
    final fail = <bool>[false];
    File? got;
    final bn = banglaTerm(w.bn);
    final en = englishTerm(w.en);
    got = await _wiki('bn', bn, out, fail);
    got ??= await _pixabay(en, out, fail);
    got ??= await _openverse(en, out, fail);
    got ??= await _wikimedia(en, out, fail);
    if (got == null && en.isNotEmpty) {
      final cap = en[0].toUpperCase() + en.substring(1);
      got = await _wiki('en', cap, out, fail);
    }
    if (got == null && !fail[0]) {
      await File('${d.path}/${id}_hq.none').writeAsString('1');
    }
    return got;
  }

  static Future<File?> _download(String url, File out, List<bool> fail) async {
    try {
      final r = await http
          .get(Uri.parse(url), headers: _ua)
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.bodyBytes.length < 2000) {
        if (r.statusCode != 200) fail[0] = true;
        return null;
      }
      await out.writeAsBytes(r.bodyBytes);
      return out;
    } catch (_) {
      fail[0] = true;
      return null;
    }
  }

  static Future<File?> _wiki(
      String lang, String title, File out, List<bool> fail) async {
    if (title.isEmpty) return null;
    try {
      final u = Uri.https('$lang.wikipedia.org', '/w/api.php', {
        'action': 'query',
        'format': 'json',
        'redirects': '1',
        'prop': 'pageimages|pageprops',
        'piprop': 'thumbnail',
        'pithumbsize': '1024',
        'pilicense': 'any',
        'ppprop': 'disambiguation',
        'titles': title,
      });
      final r = await http.get(u, headers: _ua).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) {
        fail[0] = true;
        return null;
      }
      final q = (jsonDecode(r.body) as Map)['query'];
      final pages = q is Map ? q['pages'] : null;
      if (pages is! Map) return null;
      for (final p in pages.values) {
        if (p is! Map || p.containsKey('missing')) continue;
        final props = p['pageprops'];
        if (props is Map && props.containsKey('disambiguation')) continue;
        final th = p['thumbnail'];
        if (th is! Map) continue;
        final wd = th['width'];
        if (wd is int && wd < 400) continue;
        return await _download('${th['source']}', out, fail);
      }
    } catch (_) {
      fail[0] = true;
    }
    return null;
  }

  static Future<File?> _pixabay(String q, File out, List<bool> fail) async {
    const key = String.fromEnvironment('PIXABAY_KEY');
    if (key.isEmpty || q.isEmpty) return null;
    final last = q.split(' ').last;
    for (final type in const ['vector', 'illustration']) {
      try {
        final r = await http
            .get(Uri.parse(
                'https://pixabay.com/api/?key=$key&q=${Uri.encodeQueryComponent(q)}&image_type=$type&per_page=20&safe_search=true&order=popular&min_width=800'))
            .timeout(const Duration(seconds: 12));
        if (r.statusCode != 200) {
          fail[0] = true;
          continue;
        }
        final hits = (jsonDecode(r.body) as Map)['hits'] as List;
        for (final h in hits) {
          final tags = ('${(h as Map)['tags']}')
              .toLowerCase()
              .split(',')
              .map((e) => e.trim())
              .toList();
          if (tags.contains(q) || tags.contains(last)) {
            final f = await _download('${h['largeImageURL'] ?? h['webformatURL']}', out, fail);
            if (f != null) return f;
          }
        }
      } catch (_) {
        fail[0] = true;
      }
    }
    return null;
  }

  static Future<File?> _openverse(String q, File out, List<bool> fail) async {
    if (q.isEmpty) return null;
    try {
      final u = Uri.https('api.openverse.org', '/v1/images/', {
        'q': q,
        'page_size': '10',
        'license_type': 'all',
        'filter_dead': 'false',
      });
      final r =
          await http.get(u, headers: _ua).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) {
        fail[0] = true;
        return null;
      }
      final results = (jsonDecode(r.body) as Map)['results'];
      if (results is! List) return null;
      final first = q.split(' ').first;
      final wordRe = RegExp(r'\b' + RegExp.escape(first) + r'\b');
      for (final x in results) {
        if (x is! Map) continue;
        final title = '${x['title']}'.toLowerCase();
        final tags = '${x['tags']}'.toLowerCase();
        if (!wordRe.hasMatch(title) && !wordRe.hasMatch(tags)) continue;
        final url = x['url'] ?? x['thumbnail'];
        if (url is String) {
          final f = await _download(url, out, fail);
          if (f != null) return f;
        }
      }
    } catch (_) {
      fail[0] = true;
    }
    return null;
  }

  static Future<File?> _wikimedia(String q, File out, List<bool> fail) async {
    if (q.isEmpty) return null;
    try {
      final u = Uri.https('commons.wikimedia.org', '/w/api.php', {
        'action': 'query',
        'format': 'json',
        'generator': 'search',
        'gsrsearch': '$q filetype:bitmap',
        'gsrnamespace': '6',
        'gsrlimit': '10',
        'prop': 'imageinfo',
        'iiprop': 'url|size',
        'iiurlwidth': '1024',
      });
      final r =
          await http.get(u, headers: _ua).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) {
        fail[0] = true;
        return null;
      }
      final pages = ((jsonDecode(r.body) as Map)['query'] as Map?)?['pages'];
      if (pages is! Map) return null;
      for (final p in pages.values) {
        if (p is! Map) continue;
        final info = p['imageinfo'];
        if (info is! List || info.isEmpty) continue;
        final first = info.first;
        if (first is! Map) continue;
        final w = first['thumbwidth'];
        if (w is int && w < 400) continue;
        final url = first['thumburl'] ?? first['url'];
        if (url is String) {
          final f = await _download(url, out, fail);
          if (f != null) return f;
        }
      }
    } catch (_) {
      fail[0] = true;
    }
    return null;
  }

  // নিজের বাছা ছবি (গ্যালারি/ক্যামেরা): স্বয়ংক্রিয় খোঁজ আর এটা বদলাবে না
  static Future<void> setFromFile(int id, String path) async {
    final d = await dir();
    final f = File('${d.path}/${id}_hq.jpg');
    if (path != f.path) await File(path).copy(f.path);
    await _rm('${d.path}/${id}_hq.none');
    await File('${d.path}/${id}_hq.manual').writeAsString('1');
    imageCache.clear();
  }

  // ছবির লিংক (Chrome/Pinterest থেকে কপি করা) দিয়ে ছবি বসানো
  static Future<bool> setFromUrl(int id, String url) async {
    final d = await dir();
    final f = File('${d.path}/${id}_hq.jpg');
    final fail = <bool>[false];
    final got = await _download(url.trim(), f, fail);
    if (got == null) return false;
    await _rm('${d.path}/${id}_hq.none');
    await File('${d.path}/${id}_hq.manual').writeAsString('1');
    imageCache.clear();
    return true;
  }

  // ছবি সরানো (আর স্বয়ংক্রিয়ভাবে খুঁজবে না)
  static Future<void> clear(int id) async {
    final d = await dir();
    await _rm('${d.path}/${id}_hq.jpg');
    await _rm('${d.path}/${id}_hq.manual');
    await File('${d.path}/${id}_hq.none').writeAsString('1');
    imageCache.clear();
  }

  // আবার স্বয়ংক্রিয়ভাবে খোঁজা। নিজের বাছা ছবি থাকলে force ছাড়া ছোঁয়া হয় না
  static Future<void> reset(int id, {bool force = false}) async {
    final d = await dir();
    if (!force && await File('${d.path}/${id}_hq.manual').exists()) return;
    await _rm('${d.path}/${id}_hq.jpg');
    await _rm('${d.path}/${id}_hq.none');
    await _rm('${d.path}/${id}_hq.manual');
    imageCache.clear();
  }

  static Future<void> _rm(String p) async {
    try {
      final f = File(p);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
