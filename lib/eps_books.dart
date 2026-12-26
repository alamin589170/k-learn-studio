import 'package:flutter/material.dart';
import 'covers.dart';
import 'library.dart';
import 'style.dart';

// মূল ইন্টারফেসে KIIP Learning Center-এর নিচে EPS বইয়ের কার্ড।
// ভিতরে KIIP বাদে অডিও আছে এমন সব বই সিরিয়াল অনুযায়ী:
// EPS নতুন ১, ২ → EPS পুরাতন ১, ২ → ট্রেনিং বই (너도나도 বাংলা অনুবাদ)
// → নিউ উরি শব্দার্থ বই।
const String _epsCover =
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/covers/eps1.jpg';

bool _isEpsNew(Map<String, Object?> b, int n) {
  final t = '${b['title'] ?? ''}'.toLowerCase();
  return t.contains('new eps') && t.contains('book $n');
}

bool _isEpsOld(Map<String, Object?> b, int n) {
  final t = '${b['title'] ?? ''}'.toLowerCase();
  return t.contains('old eps') && t.contains('book $n');
}

bool _isTraining(Map<String, Object?> b) {
  final t = '${b['title'] ?? ''}';
  return t.contains('너도나도') && t.contains('বাংলা অনুবাদ');
}

bool _isWoori(Map<String, Object?> b) {
  final t = '${b['title'] ?? ''}'.toLowerCase();
  return t.contains('new woori word');
}

Future<List<Map<String, Object?>>> _epsBooks() async {
  final all = await BookDb.books(cloud: true);
  Map<String, Object?>? pick(bool Function(Map<String, Object?>) test) {
    for (final b in all) {
      if (test(b)) return b;
    }
    return null;
  }

  final picked = [
    pick((b) => _isEpsNew(b, 1)),
    pick((b) => _isEpsNew(b, 2)),
    pick((b) => _isEpsOld(b, 1)),
    pick((b) => _isEpsOld(b, 2)),
    pick(_isTraining),
    pick(_isWoori),
  ];
  return [
    for (final b in picked)
      if (b != null) b,
  ];
}

String _label(Map<String, Object?> b) {
  if (_isEpsNew(b, 1)) return 'EPS নতুন বই ১ (বাংলা অনুবাদ)';
  if (_isEpsNew(b, 2)) return 'EPS নতুন বই ২ (বাংলা অনুবাদ)';
  if (_isEpsOld(b, 1)) return 'EPS পুরাতন বই ১';
  if (_isEpsOld(b, 2)) return 'EPS পুরাতন বই ২';
  if (_isTraining(b)) return 'ট্রেনিং বই 너도나도한국어 (বাংলা অনুবাদ)';
  return 'নিউ উরি শব্দার্থ বই (New Woori Word Book)';
}

class EpsBooksCard extends StatelessWidget {
  final bool dark;
  const EpsBooksCard({super.key, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const EpsBooksPage())),
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0B3D5C),
                  Color(0xFF0E6E8C),
                  Color(0xFF082A42)
                ],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                  color: const Color(0xFFD4AF37).withOpacity(0.8), width: 1.3),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 6)),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
              child: Row(
                children: [
                  // EPS বইয়ের কভার লোগো
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 46,
                      height: 60,
                      child: BookCoverImage(
                        thumb: _epsCover,
                        colors: const [Color(0xFF0B3D5C), Color(0xFF0E6E8C)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('EPS বই',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900)),
                        Text(
                            '৬টি বই সিরিয়াল অনুযায়ী • অধ্যায় ও অডিওসহ',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.85),
                                fontSize: 12.5,
                                height: 1.3)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: dark ? Colors.white : cs.onSurface, size: 26),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EpsBooksPage extends StatefulWidget {
  const EpsBooksPage({super.key});
  @override
  State<EpsBooksPage> createState() => _EpsBooksPageState();
}

class _EpsBooksPageState extends State<EpsBooksPage> {
  List<Map<String, Object?>> books = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      books = await _epsBooks();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('EPS বই')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                for (final e in books.asMap().entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => BookPage(book: e.value))),
                        child: Container(
                          decoration: cardDeco(context, 18),
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 84,
                                  height: 112,
                                  child: BookCoverImage(
                                    thumb: resolveCoverThumb(e.value),
                                    colors: const [
                                      Color(0xFF0B3D5C),
                                      Color(0xFF0E6E8C)
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('${const ['১','২','৩','৪','৫','৬'][e.key]}. ${_label(e.value)}',
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            height: 1.3)),
                                    const SizedBox(height: 4),
                                    Text(_isWoori(e.value) ? 'শব্দার্থ বই • চাপ দিয়ে খুলুন' : 'অধ্যায় ও অডিওসহ • চাপ দিয়ে খুলুন',
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            color: softText(context))),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  'KIIP বই KIIP Learning Center-এ আছে।',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: softText(context)),
                ),
              ],
            ),
    );
  }
}

// rebuild 2026-12-26
