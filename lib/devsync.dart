import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'catalog.dart';
import 'resume.dart';
import 'vocab.dart';
import 'wordimg.dart';

// ডেভেলপার-সংশোধন ব্যবস্থা (v2.0.3):
// টোকেন থাকলে (শুধু ডেভেলপারের ফোনে) অ্যাপে করা যেকোনো সংশোধন
// নিজে থেকে GitHub সার্ভারে জমা হয়, তারপর সব ব্যবহারকারীর অ্যাপে
// অটোমেটিক পৌঁছায় — নতুন APK লাগে না:
//   শব্দের অর্থ/উচ্চারণ/উদাহরণ/মুছে ফেলা -> data/catalog.json
//   শব্দের ছবি (বাছা/সরানো/অটো)        -> data/word-images.json
//                                          + data/word-img-corr/<hash>.jpg.b64
//   গল্প (নাম/বাক্য/শব্দ/কুইজ/ছবি)      -> data/stories.json
//                                          + data/story-img-corr/<id>.jpg.b64
//   বই (নাম/ক্যাটাগরি/কভার/অধ্যায়/সাজানো) -> data/catalog.json
//                                          + data/book-cover-corr/<cid>.jpg.b64
// টোকেন না থাকলে কোনো push হয় না; সাধারণ ব্যবহারকারীর বদল শুধু
// তার নিজের ফোনেই থাকে (local), সার্ভারে যোগ হয় না।
// টোকেন কোডে নেই — সেটিংসে ডেভেলপার নিজে বসান, শুধু তার ফোনে থাকে।
class DevSync {
  static const String repo = 'alamin589170/k-learn-studio';
  static const String path = 'data/catalog.json';
  static const String _raw =
      'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/';

  // একটাই টোকেন সব পথে: সেটিংসের devtoken, না থাকলে পুরনো ghtoken
  static Future<String> token() async {
    final t = ((await Resume.getStr('devtoken')) ?? '').trim();
    if (t.isNotEmpty) return t;
    try {
      final db = await Db.get();
      final r =
          await db.query('settings', where: 'k = ?', whereArgs: ['ghtoken']);
      return r.isEmpty ? '' : '${r.first['v']}'.trim();
    } catch (_) {
      return '';
    }
  }

  static Future<bool> enabled() async => (await token()).isNotEmpty;

  static Map<String, String> _h(String t) => {
        'Authorization': 'Bearer $t',
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'KLearnStudio',
      };

  // টোকেন কাজ করছে কি না
  static Future<String> check() async {
    final t = await token();
    if (t.isEmpty) return 'টোকেন দেওয়া নেই';
    try {
      final r = await http
          .get(Uri.parse('https://api.github.com/repos/$repo/contents/$path'),
              headers: _h(t))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) return 'সংযোগ ঠিক আছে ✔';
      if (r.statusCode == 401) return 'টোকেন ভুল বা মেয়াদ শেষ';
      if (r.statusCode == 404) return 'repo বা ফাইল পাওয়া যায়নি (টোকেনের অনুমতি দেখুন)';
      return 'সমস্যা: ${r.statusCode}';
    } catch (_) {
      return 'ইন্টারনেট সমস্যা';
    }
  }

  // সার্ভারের একটি JSON ফাইল পড়ে বদলে আবার জমা দেয় (rev বাড়ায়)।
  // টোকেন না থাকলে '' ফেরে (কিছুই পাঠানো হয় না)।
  static Future<String> _mutateJson(
    String file,
    String message,
    void Function(Map<String, dynamic> data) mutate, {
    String okMsg = 'সবার অ্যাপের জন্য সার্ভারে জমা হয়েছে ✔',
    bool pretty = true,
  }) async {
    final t = await token();
    if (t.isEmpty) return '';
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final url =
            Uri.parse('https://api.github.com/repos/$repo/contents/$file');
        final g = await http
            .get(url, headers: _h(t))
            .timeout(const Duration(seconds: 20));
        if (g.statusCode != 200) return 'সার্ভারে পাঠানো যায়নি (${g.statusCode})';
        final meta = jsonDecode(g.body) as Map;
        final sha = '${meta['sha']}';
        final text = utf8
            .decode(base64.decode('${meta['content']}'.replaceAll('\n', '')));
        final data = jsonDecode(text) as Map<String, dynamic>;
        mutate(data);
        data['rev'] = (int.tryParse('${data['rev']}') ?? 0) + 1;
        final out = pretty
            ? const JsonEncoder.withIndent('  ').convert(data)
            : jsonEncode(data);
        final p = await http
            .put(url,
                headers: _h(t),
                body: jsonEncode({
                  'message': message,
                  'content': base64.encode(utf8.encode(out)),
                  'sha': sha,
                }))
            .timeout(const Duration(seconds: 30));
        if (p.statusCode == 200 || p.statusCode == 201) return okMsg;
        if (p.statusCode == 409 && attempt == 0) continue;
        return 'সার্ভারে পাঠানো যায়নি (${p.statusCode})';
      } catch (_) {
        return 'সার্ভারে পাঠানো যায়নি (ইন্টারনেট?)';
      }
    }
    return 'সার্ভারে পাঠানো যায়নি';
  }

  // থিম মুছে ফেলা (শুধু ওনার টোকেনে): data/theme.json-এর
  // deletedThemes-এ নাম যোগ হয়, সব ব্যবহারকারীর অ্যাপ থেকে সরে যায়।
  static Future<String> deleteTheme(String name) {
    return _mutateJson('data/theme.json', 'থিম মুছে ফেলা: $name', (d) {
      final list = (d['deletedThemes'] is List)
          ? List.of(d['deletedThemes'] as List)
          : <dynamic>[];
      if (!list.contains(name)) list.add(name);
      d['deletedThemes'] = list;
    }, okMsg: 'থিম সার্ভার থেকে মুছে গেছে ✔');
  }

  // ছবির ফাইল সার্ভারে .b64 লেখা হিসেবে জমা (অন্য ছবির মতোই পদ্ধতি)।
  // সফল হলে সবার অ্যাপে চলবে এমন raw লিংক ফেরে, নইলে null।
  static Future<String?> uploadImageB64(String file, String localPath) async {
    final t = await token();
    if (t.isEmpty) return null;
    try {
      final bytes = await File(localPath).readAsBytes();
      if (bytes.length < 1000) return null;
      final url =
          Uri.parse('https://api.github.com/repos/$repo/contents/$file');
      String? sha;
      final g = await http
          .get(url, headers: _h(t))
          .timeout(const Duration(seconds: 20));
      if (g.statusCode == 200) {
        sha = '${(jsonDecode(g.body) as Map)['sha']}';
      }
      final p = await http
          .put(url,
              headers: _h(t),
              body: jsonEncode({
                'message': 'ছবি সংশোধন: $file',
                'content': base64.encode(utf8.encode(base64.encode(bytes))),
                if (sha != null) 'sha': sha,
              }))
          .timeout(const Duration(seconds: 60));
      if (p.statusCode == 200 || p.statusCode == 201) return '$_raw$file';
      return null;
    } catch (_) {
      return null;
    }
  }

  // একটি শব্দ নতুন হলে words-এ, আগের শব্দ বদলালে corrections-এ যোগ করে।
  // কোরিয়ান শব্দটাই বদলে গেলে পুরনো ভুল শব্দ সবার ফোন থেকে মুছতে
  // deleted তালিকায় (oldKo, oldBn) জমা হয়।
  static Future<String> pushWord(
      {required String oldKo,
      String oldBn = '',
      required Word w,
      required bool isNew}) {
    return _mutateJson(path, isNew ? 'নতুন শব্দ: ${w.ko}' : 'সংশোধন: ${w.ko}',
        (cat) {
      final row = [w.ko, w.pron, w.bn, w.en, w.ex];
      final words =
          (cat['words'] is List) ? List.of(cat['words'] as List) : <dynamic>[];
      final fixes = (cat['corrections'] is List)
          ? List.of(cat['corrections'] as List)
          : <dynamic>[];
      final deleted = (cat['deleted'] is List)
          ? List.of(cat['deleted'] as List)
          : <dynamic>[];
      words.removeWhere((e) => e is List && e.isNotEmpty && '${e[0]}' == oldKo);
      fixes.removeWhere((e) => e is List && e.isNotEmpty && '${e[0]}' == oldKo);
      deleted
          .removeWhere((e) => e is List && e.isNotEmpty && '${e[0]}' == w.ko);
      if (isNew || oldKo != w.ko) {
        words.add(row);
        if (!isNew && oldKo.isNotEmpty) {
          deleted.removeWhere(
              (e) => e is List && e.isNotEmpty && '${e[0]}' == oldKo);
          deleted.add([oldKo, oldBn]);
        }
      } else {
        fixes.add(row);
      }
      cat['words'] = words;
      cat['corrections'] = fixes;
      cat['deleted'] = deleted;
    });
  }

  // শব্দ মুছে ফেলা সবার ফোনে পৌঁছায় (ko+bn মিললে তবেই মুছবে)
  static Future<String> pushWordDelete(String ko, String bn) {
    return _mutateJson(path, 'শব্দ মুছে ফেলা: $ko', (cat) {
      final words =
          (cat['words'] is List) ? List.of(cat['words'] as List) : <dynamic>[];
      final fixes = (cat['corrections'] is List)
          ? List.of(cat['corrections'] as List)
          : <dynamic>[];
      final deleted = (cat['deleted'] is List)
          ? List.of(cat['deleted'] as List)
          : <dynamic>[];
      words.removeWhere((e) => e is List && e.isNotEmpty && '${e[0]}' == ko);
      fixes.removeWhere((e) => e is List && e.isNotEmpty && '${e[0]}' == ko);
      deleted.removeWhere((e) => e is List && e.isNotEmpty && '${e[0]}' == ko);
      deleted.add([ko, bn]);
      cat['words'] = words;
      cat['corrections'] = fixes;
      cat['deleted'] = deleted;
    });
  }

  // শব্দের ছবি সংশোধন: বাছা ছবি সার্ভারে উঠে word-images.json-এ
  // শব্দের hash দিয়ে বসে; সরালে 'none' (সবার ফোনে ছবি থাকবে না);
  // অটো ছবিতে ফিরলে সংশোধন উঠে যায়। টোকেন না থাকলে '' (শুধু local)।
  static Future<String> pushWordImage({
    required String ko,
    required String bn,
    String? pickedPath,
    bool removed = false,
    bool research = false,
  }) async {
    if (pickedPath == null && !removed && !research) return '';
    if (!await enabled()) return '';
    final hash = WordImg.wordHash(ko, bn);
    String? url;
    if (pickedPath != null) {
      url =
          await uploadImageB64('data/word-img-corr/$hash.jpg.b64', pickedPath);
      if (url == null) return 'ছবি সার্ভারে পাঠানো যায়নি';
    }
    return _mutateJson('data/word-images.json', 'শব্দের ছবি সংশোধন: $ko',
        (data) {
      final images = (data['images'] is Map)
          ? Map<String, dynamic>.from(data['images'] as Map)
          : <String, dynamic>{};
      if (url != null) {
        images[hash] = url;
      } else if (removed) {
        images[hash] = 'none';
      } else {
        images.remove(hash);
      }
      data['images'] = images;
    }, okMsg: 'ছবি সবার অ্যাপের জন্য সার্ভারে জমা হয়েছে ✔', pretty: false);
  }

  // গল্পের পুরো সংশোধিত রূপ সার্ভারের stories.json-এ বসে (id দিয়ে)
  static Future<String> pushStory(Map<String, dynamic> story) {
    final id = '${story['id'] ?? ''}';
    if (id.isEmpty) return Future.value('');
    return _mutateJson('data/stories.json', 'গল্প সংশোধন: $id', (data) {
      final stories = (data['stories'] is List)
          ? List.of(data['stories'] as List)
          : <dynamic>[];
      final i = stories.indexWhere((e) => e is Map && '${e['id']}' == id);
      if (i >= 0) {
        stories[i] = story;
      } else {
        stories.add(story);
      }
      data['stories'] = stories;
    }, okMsg: 'গল্প সবার অ্যাপের জন্য সার্ভারে জমা হয়েছে ✔', pretty: false);
  }

  // বইয়ের নাম/ক্যাটাগরি/কভার সংশোধন (Drive id দিয়ে মেলানো)
  static Future<String> pushBook({
    required String cid,
    required String title,
    required String category,
    required String cover,
  }) {
    return _mutateJson(path, 'বই সংশোধন: $title', (cat) {
      final books =
          (cat['books'] is List) ? (cat['books'] as List) : <dynamic>[];
      for (final e in books) {
        if (e is Map && driveId('${e['drive'] ?? e['id'] ?? ''}') == cid) {
          e['title'] = title;
          e['category'] = category;
          e['cover'] = cover;
        }
      }
      cat['books'] = books;
    }, okMsg: 'বই সবার অ্যাপের জন্য সার্ভারে জমা হয়েছে ✔');
  }

  // অধ্যায়ের নাম/পৃষ্ঠা সংশোধন: chapter_list-এ বসে সবার ফোনে যায়
  static Future<String> pushChapter({
    required String cid,
    required int no,
    required String title,
    required int page,
    required int count,
  }) {
    return _mutateJson(path, 'অধ্যায় সংশোধন: $no', (cat) {
      final books =
          (cat['books'] is List) ? (cat['books'] as List) : <dynamic>[];
      for (final e in books) {
        if (e is! Map || driveId('${e['drive'] ?? e['id'] ?? ''}') != cid) {
          continue;
        }
        final cl = (e['chapter_list'] is List)
            ? List.of(e['chapter_list'] as List)
            : <dynamic>[];
        final need = count > no ? count : no;
        while (cl.length < need) {
          cl.add(['অধ্যায় ${cl.length + 1}', 0]);
        }
        cl[no - 1] = [title, page];
        e['chapter_list'] = cl;
        if ((int.tryParse('${e['chapters']}') ?? 0) < need) {
          e['chapters'] = need;
        }
      }
      cat['books'] = books;
    }, okMsg: 'অধ্যায় সবার অ্যাপের জন্য সার্ভারে জমা হয়েছে ✔');
  }

  // সব অধ্যায় একসঙ্গে (নাম+পৃষ্ঠা) একবারেই সার্ভারে
  static Future<String> pushChapterList(
      String cid, List<List<Object>> rows, int count) {
    return _mutateJson(path, 'অধ্যায় তালিকা সংশোধন', (cat) {
      final books =
          (cat['books'] is List) ? (cat['books'] as List) : <dynamic>[];
      for (final e in books) {
        if (e is Map && driveId('${e['drive'] ?? e['id'] ?? ''}') == cid) {
          e['chapter_list'] = rows;
          e['chapters'] = count;
        }
      }
      cat['books'] = books;
    }, okMsg: 'অধ্যায় সবার অ্যাপের জন্য সার্ভারে জমা হয়েছে ✔');
  }

  // অধ্যায় সংখ্যা (০ = অধ্যায় সিস্টেম বন্ধ) সার্ভারে
  static Future<String> pushBookChapters(String cid, int count) {
    return _mutateJson(path, 'অধ্যায় সংখ্যা: $count', (cat) {
      final books =
          (cat['books'] is List) ? (cat['books'] as List) : <dynamic>[];
      for (final e in books) {
        if (e is Map && driveId('${e['drive'] ?? e['id'] ?? ''}') == cid) {
          e['chapters'] = count;
        }
      }
      cat['books'] = books;
    }, okMsg: 'সবার অ্যাপের জন্য সার্ভারে জমা হয়েছে ✔');
  }

  // বইয়ের সাজানো (ক্যাটাগরি ও ক্রম) সার্ভারে জমা: entries হলো
  // [driveId, category] জোড়ার তালিকা, দেখানোর ক্রমে। টোকেন না থাকলে
  // কিছুই পাঠানো হয় না—সাধারণ ব্যবহারকারী সার্ভারের সাজানো বদলাতে পারে না।
  static Future<String> pushArrangement(List<List<String>> entries) async {
    if (!await enabled()) return 'ডেভেলপার টোকেন নেই—সার্ভারে সেভ করা যাবে না';
    return _mutateJson(path, 'বইয়ের সাজানো হালনাগাদ', (cat) {
      final books =
          (cat['books'] is List) ? (cat['books'] as List) : <dynamic>[];
      final byId = <String, Map<String, dynamic>>{};
      for (final e in books) {
        if (e is Map) {
          final id = driveId('${e['drive'] ?? e['id'] ?? ''}');
          if (id != null) byId[id] = Map<String, dynamic>.from(e);
        }
      }
      final out = <Map<String, dynamic>>[];
      final used = <String>{};
      for (final en in entries) {
        final b = byId[en[0]];
        if (b == null || used.contains(en[0])) continue;
        used.add(en[0]);
        b['category'] = en[1];
        out.add(b);
      }
      // মাঝখানে যোগ হওয়া নতুন বই শেষে আগের মতোই থাকবে
      for (final e in books) {
        if (e is! Map) continue;
        final id = driveId('${e['drive'] ?? e['id'] ?? ''}');
        if (id != null && !used.contains(id)) {
          out.add(Map<String, dynamic>.from(e));
        }
      }
      cat['books'] = out;
    }, okMsg: 'সবার অ্যাপের জন্য সার্ভারে সেভ হয়েছে ✔');
  }
}
