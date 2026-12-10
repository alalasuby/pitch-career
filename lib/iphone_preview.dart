import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'iphone_preview_store.dart';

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
  PreviewSaveStore? _saveStore;
  Map<String, String> _startupSaves = {};
  final _pendingWrites = <String, String>{};
  final _failedWrites = <String>{};
  Future<void> _saveQueue = Future<void>.value();
  bool _configured = false;
  bool _starting = false;
  bool _loading = true;
  bool _failed = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_openGame());
  }

  static bool _isGamePage(String url) {
    final uri = Uri.tryParse(url);
    return uri?.scheme == 'file' && uri!.path.endsWith('/$_asset');
  }

  Future<void> _openGame() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _starting = false;
    try {
      await _configureController();
      final store = _saveStore ??=
          PreviewSaveStore(await getApplicationSupportDirectory());
      await _saveQueue;
      _startupSaves = await store.read();
      if (mounted) await _controller.loadFlutterAsset(_asset);
    } catch (error) {
      debugPrint('Could not open the bundled game (${error.runtimeType}).');
      _showLoadError();
    }
  }

  Future<void> _configureController() async {
    if (_configured) return;
    await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _controller.enableZoom(false);
    await _controller.setBackgroundColor(_background);
    await _controller.setOnJavaScriptConfirmDialog(_confirm);
    await _controller.addJavaScriptChannel(
      previewSaveChannel,
      onMessageReceived: (message) => _queueSave(message.message),
    );
    await _controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          return _isGamePage(request.url) || uri?.scheme == 'blob'
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
        onPageFinished: (url) {
          if (_isGamePage(url)) unawaited(_startGame());
        },
        onWebResourceError: (error) {
          if (_loading && error.isForMainFrame == true) {
            debugPrint('Could not load the game page (${error.errorCode}).');
            _showLoadError();
          }
        },
      ),
    );
    _configured = true;
  }

  Future<void> _startGame() async {
    if (!mounted || _starting || !_loading || _failed) return;
    _starting = true;
    try {
      final started = await _controller.runJavaScriptReturningResult(
        'window.pitchCareerBoot(${jsonEncode(_startupSaves)})',
      );
      if (started != true) throw StateError('The game did not start.');
      if (mounted) setState(() => _loading = false);
    } catch (error) {
      debugPrint('Could not start the game (${error.runtimeType}).');
      _showLoadError();
    }
  }

  void _queueSave(String message) {
    final entry = parsePreviewSaveMessage(message);
    if (entry == null) return;
    final (key, value) = entry;
    _pendingWrites[key] = value;
    _flushWrites();
  }

  void _flushWrites() {
    final store = _saveStore;
    if (store == null) return;
    _saveQueue = _saveQueue.then((_) async {
      for (final entry in Map.of(_pendingWrites).entries) {
        try {
          await store.write(entry.key, entry.value);
          if (_pendingWrites[entry.key] == entry.value) {
            _pendingWrites.remove(entry.key);
          }
          _failedWrites.remove(entry.key);
        } catch (error) {
          _failedWrites.add(entry.key);
          debugPrint('Could not save the game (${error.runtimeType}).');
        }
      }
      final failed = _failedWrites.isNotEmpty;
      if (mounted && _saveFailed != failed) {
        setState(() => _saveFailed = failed);
      }
    });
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
            if (_saveFailed && !_loading && !_failed)
              Align(
                alignment: Alignment.bottomCenter,
                child: Material(
                  color: const Color(0xff572d34),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'セーブに失敗しました。',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                          TextButton(
                            onPressed: _flushWrites,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('再試行'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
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
                      const Text('ゲームまたは保存データを読み込めませんでした'),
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
