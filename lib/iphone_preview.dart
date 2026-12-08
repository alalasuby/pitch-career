import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _PitchCareerApp());
}

class _PitchCareerApp extends StatelessWidget {
  const _PitchCareerApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ピッチキャリア',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff52b788),
          brightness: Brightness.dark,
        ),
      ),
      home: const _GameScreen(),
    );
  }
}

class _GameScreen extends StatefulWidget {
  const _GameScreen();

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen> {
  static const _background = Color(0xff0a1423);
  static const _asset = 'assets/iphone-preview.html';

  late final WebViewController _controller = WebViewController();
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_openGame());
  }

  Future<void> _openGame() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _controller.setBackgroundColor(_background);
      await _controller.setOnJavaScriptConfirmDialog(_confirm);
      await _controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true) {
              debugPrint(error.description);
              _showLoadError();
            }
          },
        ),
      );
      if (mounted) await _controller.loadFlutterAsset(_asset);
    } catch (error) {
      debugPrint('Could not load the bundled game: $error');
      _showLoadError();
    }
  }

  Future<bool> _confirm(JavaScriptConfirmDialogRequest request) async {
    if (!mounted) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Text(request.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('続ける'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _showLoadError() {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            WebViewWidget(controller: _controller),
            if (_loading)
              const ColoredBox(
                color: _background,
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_failed)
              ColoredBox(
                color: _background,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('ゲームを開けませんでした'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _openGame,
                        child: const Text('再読み込み'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
