import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

// লাইব্রেরির বই সুরক্ষা: ডাউনলোড করা PDF অ্যাপের private ফোল্ডারে
// অস্পষ্ট নামে (.kdat) বাইট-রূপান্তর করে রাখা হয়, যাতে ফাইল ম্যানেজার/
// ডাটা ফোল্ডার থেকে বের করে সরাসরি খোলা/ব্যবহার করা না যায়।
// পড়ার সময়ই সাময়িকভাবে খুলে দেওয়া হয়, পেজ বন্ধ হলে মুছে যায়।
// সৎ সীমা: root করা ফোন/স্ক্রিনশট পুরোপুরি আটকানো যায় না।

const _key = <int>[
  0x4B, 0x2D, 0x4C, 0x65, 0x61, 0x72, 0x6E, 0x21,
  0x53, 0x74, 0x75, 0x64, 0x69, 0x6F, 0x23, 0x37,
];

Uint8List _xor(Uint8List b, int offset) {
  final out = Uint8List(b.length);
  for (var i = 0; i < b.length; i++) {
    out[i] = b[i] ^ _key[(offset + i) % _key.length] ^ ((offset + i) >> 8 & 0xFF);
  }
  return out;
}

Future<void> _transform(File src, File dst) async {
  final sink = dst.openWrite();
  var offset = 0;
  await for (final chunk in src.openRead()) {
    final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    sink.add(_xor(bytes, offset));
    offset += bytes.length;
  }
  await sink.close();
}

bool isVaultPath(String? path) =>
    path != null && path.toLowerCase().endsWith('.kdat');

/// ডাউনলোড করা PDF-কে vault ফাইলে বদলে দেয়, আসল PDF মুছে ফেলে।
Future<String> vaultStore(File pdf, String seed) async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory(p.join(dir.path, 'pdfs'));
  await folder.create(recursive: true);
  final name = 'b${seed.hashCode.abs().toRadixString(16)}.kdat';
  final dest = File(p.join(folder.path, name));
  await _transform(pdf, dest);
  try {
    await pdf.delete();
  } catch (_) {}
  return dest.path;
}

/// পড়ার জন্য vault ফাইল সাময়িক private cache-এ খুলে দেয়।
Future<String?> vaultOpen(String vaultPath) async {
  try {
    final src = File(vaultPath);
    if (!await src.exists()) return null;
    final cache = await getTemporaryDirectory();
    final tmp = File(p.join(
        cache.path, 'r${DateTime.now().microsecondsSinceEpoch}.bin'));
    await _transform(src, tmp);
    return tmp.path;
  } catch (_) {
    return null;
  }
}

/// পুরনো cloud_*.pdf থাকলে vault-এ বদলে নতুন পথ দেয়; না হলে আগের পথই।
Future<String?> vaultMigrate(String? path) async {
  if (path == null || path.isEmpty) return path;
  if (isVaultPath(path)) return path;
  final base = p.basename(path).toLowerCase();
  if (!base.startsWith('cloud_') || !base.endsWith('.pdf')) return path;
  final f = File(path);
  if (!await f.exists()) {
    // আগেই vault হয়ে থাকতে পারে
    final dir = await getApplicationDocumentsDirectory();
    final seed = base.replaceAll('cloud_', '').replaceAll('.pdf', '');
    final cand = File(p.join(dir.path, 'pdfs',
        'b${seed.hashCode.abs().toRadixString(16)}.kdat'));
    if (await cand.exists()) return cand.path;
    return path;
  }
  try {
    final seed = base.replaceAll('cloud_', '').replaceAll('.pdf', '');
    return await vaultStore(f, seed);
  } catch (_) {
    return path;
  }
}
