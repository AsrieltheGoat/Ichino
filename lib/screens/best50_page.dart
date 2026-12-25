import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../models/best50.dart';
import '../models/query_song.dart';
import '../state/app_controller.dart';
import '../widgets/best50_board.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/window_frame.dart';

class Best50Page extends StatefulWidget {
  const Best50Page({super.key, required this.controller});

  final AppController controller;

  @override
  State<Best50Page> createState() => _Best50PageState();
}

class _Best50PageState extends State<Best50Page> {
  final _imageKey = GlobalKey();
  bool _saving = false;

  Future<void> _save(Best50 data) async {
    setState(() => _saving = true);
    try {
      // 和屏幕复用解码缓存，避免刚进入时保存出一张没有封面的图。
      final images = {
        if (data.iconId > 0) Best50Board.artwork('icon', data.iconId),
        for (final row in [...data.best35, ...data.best15])
          Best50Board.artwork('jacket', row.jacketId),
      };
      await Future.wait([
        for (final image in images)
          precacheImage(image, context, onError: (_, _) {}),
      ]).timeout(const Duration(seconds: 20), onTimeout: () => []);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !widget.controller.isLoggedIn) return;
      final boundary = _imageKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) return;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final ByteData? png;
      try {
        png = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (png == null) throw StateError('PNG encoding failed');
      if (!mounted || !widget.controller.isLoggedIn) return;
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save B50 image',
        fileName: 'B50.png',
        mimeType: 'image/png',
        bytes: png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      );
      if (mounted && saved != null) showIchinoSnack(context, 'B50 image saved');
    } catch (error) {
      if (mounted) showIchinoSnack(context, 'Save failed · $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _refresh(bool retryCatalog) async {
    final controller = widget.controller;
    if (retryCatalog) {
      setState(() => controller.songQueryService.refresh(fits: false));
    }
    final ok = await controller.refreshSnapshot();
    if (mounted && !ok) showIchinoSnack(context, 'Account sync failed', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => FutureBuilder<List<QuerySong>>(
        future: controller.isLoggedIn
            ? controller.songQueryService.songs
            : null,
        builder: _buildPage,
      ),
    );
  }

  Widget _buildPage(
    BuildContext context,
    AsyncSnapshot<List<QuerySong>> catalog,
  ) {
    final controller = widget.controller;
    final loggedIn = controller.isLoggedIn;
    final snapshot = loggedIn ? controller.snapshot : null;
    final data = snapshot == null
        ? null
        : Best50.fromSnapshot(
            snapshot,
            catalog.data ?? const [],
            mapping: controller.mapping,
          );
    final loading = controller.busyRefresh || controller.busyLogin;
    final hasScores = data != null && !data.isEmpty;
    final actionsEnabled = !_saving && !controller.isBusy;
    final loadingSongs = catalog.connectionState == ConnectionState.waiting;

    String emptyMessage() {
      if (!loggedIn) return 'Log in first';
      if (loading) return 'Syncing account data…';
      if (snapshot == null) return 'Refresh to sync account data';
      if (snapshot.warnings.any((w) => w.startsWith('GetUserRatingApi:'))) {
        return 'B50 sync failed. Refresh to try again.';
      }
      return 'No B50 scores yet';
    }

    // 宽窗口的拖动区覆盖整行，窄窗口只需避开右侧窗口按钮。
    final dragBar =
        kCustomWindowFrame && MediaQuery.sizeOf(context).width >= 1040;
    final toolbar = AppBar(
      primary: false,
      title: const Text('B50'),
      scrolledUnderElevation: 0,
      actions: [
        if (loggedIn)
          IconButton(
            tooltip: 'Refresh B50',
            onPressed: actionsEnabled ? () => _refresh(catalog.hasError) : null,
            icon: const IchinoIcon(Icons.sync_rounded),
          ),
        if (hasScores)
          IconButton(
            tooltip: 'Save B50 image',
            onPressed: actionsEnabled && !loadingSongs
                ? () => _save(data)
                : null,
            icon: const IchinoIcon(Icons.cloud_download_rounded),
          ),
        SizedBox(
          width: kCustomWindowFrame && !dragBar
              ? kInlineChromeReservedWidth
              : 8,
        ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        minimum: EdgeInsets.only(top: dragBar ? kInlineChromeInset : 0),
        child: Column(
          children: [
            SizedBox(height: kToolbarHeight, child: toolbar),
            if (_saving || loading || (hasScores && loadingSongs))
              const LinearProgressIndicator(),
            Expanded(
              child: hasScores
                  ? _board(data)
                  : Center(child: Text(emptyMessage())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _board(Best50 data) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 只在保存时绘制完整的五列版，屏幕宽度和滚动位置都不影响输出。
        if (_saving)
          ExcludeSemantics(
            child: FittedBox(
              child: RepaintBoundary(
                key: _imageKey,
                child: Best50Board(data: data),
              ),
            ),
          ),
        ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1600),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final columns = (box.maxWidth / 245).floor().clamp(1, 5);
                    return SizedBox(
                      width: box.maxWidth,
                      child: FittedBox(
                        child: Best50Board(data: data, columns: columns),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
