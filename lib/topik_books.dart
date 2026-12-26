import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// TOPIK Level 1–6 বইয়ের প্লেলিস্ট (মূল ইন্টারফেসে KIIP-এর নিচে)।
// যাচাই করা তথ্য: TOPIK I = Level 1–2, TOPIK II = Level 3–6 — আলাদা
// ছয়টি বই নেই। প্রকাশক Darakwon-এর অফিসিয়াল পেজ থেকে কভার ও লিংক;
// বইগুলো দামি, অফিসিয়াল ফ্রি PDF নেই, তাই কভারে চাপ দিলে অফিসিয়াল
// পেজ খোলে (সেখানে ফ্রি MP3 ও লেকচারের তথ্যও আছে)।
class _TopikBook {
  final String title;
  final String level;
  final String cover;
  final String link;
  const _TopikBook(this.title, this.level, this.cover, this.link);
}

const _books = <_TopikBook>[
  _TopikBook(
    'Complete Guide to the TOPIK I',
    'Level 1–2',
    'https://www.darakwon.co.kr/koreanbooks/admin/Files/20220517_fulBookImgBig.jpg',
    'https://koreanbooks.darakwon.co.kr/detail.asp?bookid=174&category=7&lang=1',
  ),
  _TopikBook(
    'Complete Guide to the TOPIK II',
    'Level 3–6',
    'https://www.darakwon.co.kr/koreanbooks/admin/Files/20220517_fulBookImgBig(1).jpg',
    'https://koreanbooks.darakwon.co.kr/detail.asp?bookid=175&category=&lang=1',
  ),
  _TopikBook(
    'TOPIK Master Final I',
    'Level 1–2 • মডেল টেস্ট',
    'https://www.darakwon.co.kr/koreanbooks/admin/Files/20230620_fulBookImgBig.jpg',
    'https://koreanbooks.darakwon.co.kr/detail.asp?bookid=188&category=&lang=1',
  ),
  _TopikBook(
    'TOPIK Master Final II',
    'Level 3–6 • মডেল টেস্ট',
    'https://www.darakwon.co.kr/koreanbooks/admin/Files/20230620_fulBookImgBig(1).jpg',
    'https://koreanbooks.darakwon.co.kr/detail.asp?bookid=189&category=&lang=1',
  ),
];

class TopikPlaylistSection extends StatelessWidget {
  final bool dark;
  const TopikPlaylistSection({super.key, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final titleColor = dark ? Colors.white : cs.onSurface;
    final subColor =
        dark ? Colors.white.withOpacity(0.75) : cs.onSurface.withOpacity(0.7);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 2),
          child: Text('TOPIK Level 1–6 বই',
              style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: titleColor)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
          child: Text(
              'TOPIK I: Level 1–2 • TOPIK II: Level 3–6\nকভারে চাপ দিলে প্রকাশকের অফিসিয়াল পেজ খুলবে',
              style: TextStyle(fontSize: 12.5, height: 1.35, color: subColor)),
        ),
        SizedBox(
          height: 238,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _books.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (c, i) => _card(c, _books[i], titleColor, subColor),
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, _TopikBook b, Color titleColor,
      Color subColor) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => launchUrl(Uri.parse(b.link),
          mode: LaunchMode.externalApplication),
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                b.cover,
                width: 132,
                height: 172,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 132,
                  height: 172,
                  color: const Color(0xFF3B2A6B),
                  child: const Icon(Icons.menu_book,
                      color: Colors.white, size: 44),
                ),
                loadingBuilder: (c, child, p) => p == null
                    ? child
                    : Container(
                        width: 132,
                        height: 172,
                        color: const Color(0xFF3B2A6B),
                        child: const Center(
                            child: CircularProgressIndicator(
                                color: Colors.white)),
                      ),
              ),
            ),
            const SizedBox(height: 7),
            Text(b.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: titleColor)),
            const SizedBox(height: 2),
            Text(b.level,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: subColor)),
          ],
        ),
      ),
    );
  }
}
