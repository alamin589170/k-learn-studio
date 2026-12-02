import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dev_photo.dart';
import 'style.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const String devName = 'MD Alamin Shagor';
  static const String devAddress = 'Khulna, Bangladesh';
  static const String devEmail = 'Alamin589170@gmail.com';
  static const String devWhatsapp = '+8801923589170';
  static const String devFacebook =
      'https://www.facebook.com/share/1EGtVdRzKz/';

  static final Uint8List _photo = base64Decode(kDevPhotoB64);

  Future<void> _open(BuildContext context, Uri uri, String copyText) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      await Clipboard.setData(ClipboardData(text: copyText));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('কপি হয়েছে')));
      }
    }
  }

  Widget _row(BuildContext context, IconData icon, Color color, String label,
      String value,
      {VoidCallback? onTap}) {
    return ListTile(
      leading: IconCircle(icon: icon, color: color, size: 42),
      title:
          Text(label, style: TextStyle(fontSize: 13, color: softText(context))),
      subtitle: Text(value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: cardDeco(context, 24),
      child: Column(children: children),
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Text(t,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );

  Widget _feature(BuildContext context, IconData icon, Color color,
      String title, String sub) {
    return ListTile(
      leading: IconCircle(icon: icon, color: color, size: 42),
      title: Text(title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      subtitle: Text(sub, style: const TextStyle(fontSize: 13)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('অ্যাপ সম্পর্কে')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // অ্যাপ পরিচিতি
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: headGradient(context),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset('assets/logo.png',
                        width: 92, height: 92, fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('K-Learn Studio',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text('বাংলা থেকে কোরিয়ান, সহজে শিখুন',
                    style: TextStyle(color: Colors.white70, fontSize: 14)),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('সংস্করণ 1.0.0',
                      style: TextStyle(color: Colors.white, fontSize: 13)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // ডেভেলপার
          _head('ডেভেলপার'),
          _card(context, [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: cs.primary, width: 2),
                    ),
                    child: ClipOval(
                      child: Image.memory(
                        _photo,
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(devName,
                            style: TextStyle(
                                fontSize: 19, fontWeight: FontWeight.bold)),
                        SizedBox(height: 2),
                        Text('Developer & Designer',
                            style: TextStyle(fontSize: 14)),
                        SizedBox(height: 2),
                        Text(devAddress, style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(indent: 16, endIndent: 16),
            _row(context, Icons.chat, const Color(0xFF25A244), 'WhatsApp',
                devWhatsapp,
                onTap: () => _open(
                    context,
                    Uri.parse('https://wa.me/8801923589170'),
                    devWhatsapp)),
            _row(context, Icons.facebook, const Color(0xFF1877F2), 'Facebook',
                'MD Alamin Shagor',
                onTap: () =>
                    _open(context, Uri.parse(devFacebook), devFacebook)),
            _row(context, Icons.email, const Color(0xFFD14836), 'ইমেইল',
                devEmail,
                onTap: () => _open(context,
                    Uri(scheme: 'mailto', path: devEmail), devEmail)),
          ]),
          _head('অ্যাপের বৈশিষ্ট্য'),
          _card(context, [
            _feature(context, Icons.translate, cs.primary, 'শব্দভাণ্ডার',
                '১০,০০০+ শব্দ, উচ্চারণ, অর্থ ও উদাহরণ বাক্যসহ'),
            _feature(context, Icons.style, const Color(0xFF2A7F6B),
                '3D ফ্ল্যাশকার্ড', 'ছবিসহ কার্ড উল্টে অনুশীলন'),
            _feature(context, Icons.swap_horiz, const Color(0xFF0E9594),
                'Verb Conjugation', 'প্রতিটি ক্রিয়ার সব ব্যাকরণ রূপ'),
            _feature(context, Icons.menu_book, const Color(0xFF2F6DB5),
                'গ্রামার ও PDF বই', 'EPS-TOPIK বই সরাসরি অ্যাপে'),
            _feature(context, Icons.campaign, const Color(0xFFFB7185),
                'BOESL নোটিশ', 'সর্বশেষ নোটিশ ও ফেসবুক পেজের খবর'),
          ]),
          _head('অ্যাপ সম্পর্কে'),
          _card(context, const [
            Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'অ্যাপের ধারণা, ডিজাইন ও বিষয়বস্তু নির্ধারণ করেছেন MD Alamin Shagor। শব্দভাণ্ডার, ফ্ল্যাশকার্ড, গ্রামার ও PDF বই এক জায়গায় রেখে কোরিয়ান ভাষা শেখা সহজ করাই এর লক্ষ্য।\n\nএই অ্যাপের বই, শব্দ ও সংশোধন সবার জন্য। কেউ ভুল খুঁজে পেলে বা নতুন PDF দিতে চাইলে ডেভেলপারকে জানাতে পারেন। যাচাই হলে নতুন বই ও সংশোধন সবার অ্যাপে নিজে থেকে চলে আসবে।',
                style: TextStyle(fontSize: 15, height: 1.6),
              ),
            ),
          ]),
          _head('কৃতজ্ঞতা'),
          _card(context, [
            _row(context, Icons.photo_library, const Color(0xFF2A7F6B),
                'শব্দের ছবি', 'Pixabay ও Wikimedia'),
            _row(context, Icons.cloud, const Color(0xFF2F6DB5), 'বই সংরক্ষণ',
                'Google Drive'),
            _row(context, Icons.picture_as_pdf, const Color(0xFFD14836),
                'PDF রিডার', 'pdfrx'),
            _row(context, Icons.flutter_dash, const Color(0xFF0E9594),
                'অ্যাপ ফ্রেমওয়ার্ক', 'Flutter'),
          ]),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('© 2026 MD Alamin Shagor. সর্বস্বত্ব সংরক্ষিত।',
                  style: TextStyle(fontSize: 13, color: softText(context))),
            ),
          ),
        ],
      ),
    );
  }
}
