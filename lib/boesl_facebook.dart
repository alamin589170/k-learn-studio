import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

// BOESL ফেসবুক পেজ: অ্যাপের ভিতরেই টাইমলাইন দেখায়।
// Facebook-এর অফিসিয়াল Page Plugin ব্যবহার করা হয়েছে, তাই
// পেজের নতুন পোস্ট নিজে নিজেই এখানে আপডেট হয়।
class BoeslFacebookPage extends StatefulWidget {
  const BoeslFacebookPage({super.key});

  @override
  State<BoeslFacebookPage> createState() => _BoeslFacebookPageState();
}

class _BoeslFacebookPageState extends State<BoeslFacebookPage> {
  static const String pageUrl = 'https://www.facebook.com/boesl.gov.bd';
  static const String pluginUrl =
      'https://www.facebook.com/plugins/page.php'
      '?href=https%3A%2F%2Fwww.facebook.com%2Fboesl.gov.bd'
      '&tabs=timeline&width=500&height=1400&small_header=false'
      '&adapt_container_width=true&hide_cover=false&show_facepile=false';

  late final WebViewController _c;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(pluginUrl));
  }

  Future<void> _openExternal() async {
    try {
      await launchUrl(Uri.parse(pageUrl),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BOESL Facebook পেজ'),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            tooltip: 'Facebook অ্যাপে খুলুন',
            onPressed: _openExternal,
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _c),
          if (_loading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
