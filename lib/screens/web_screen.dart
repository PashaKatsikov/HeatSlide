import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme.dart';

/// In-app browser used for Privacy Policy and Support pages.
class WebScreen extends StatefulWidget {
  final String title;
  final String url;
  const WebScreen({super.key, required this.title, required this.url});

  @override
  State<WebScreen> createState() => _WebScreenState();
}

class _WebScreenState extends State<WebScreen> {
  WebViewController? _controller;
  bool _loading = true;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  void _bootstrap() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) => setState(() => _progress = p),
          onPageStarted: (_) => setState(() => _loading = true),
          onPageFinished: (_) => setState(() => _loading = false),
          onWebResourceError: (_) {},
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
    setState(() => _controller = controller);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: HS.obsidianSoft,
        foregroundColor: HS.ember,
        elevation: 0,
        title: Text(widget.title, style: HS.heading(19, color: HS.ember)),
        bottom: (_loading && _progress < 100)
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _progress == 0 ? null : _progress / 100,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  valueColor: const AlwaysStoppedAnimation(HS.lava),
                ),
              )
            : null,
      ),
      body: _buildWeb(),
    );
  }

  Widget _buildWeb() {
    if (_controller == null) {
      return Container(
        color: Colors.white,
        child: const Center(
          child: CircularProgressIndicator(color: HS.lava),
        ),
      );
    }
    return Container(
      color: Colors.white,
      child: WebViewWidget(controller: _controller!),
    );
  }
}
