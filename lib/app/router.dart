import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/capture/presentation/capture_page.dart';
import '../features/capture/presentation/processing_sticker_page.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/manual_crop/presentation/manual_crop_page.dart';
import '../features/sticker_editor/presentation/sticker_editor_page.dart';
import '../features/sticker_review/presentation/sticker_draft.dart';
import '../features/sticker_review/presentation/sticker_review_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const DashboardPage()),
      GoRoute(
        path: '/capture',
        builder: (context, state) => const CapturePage(),
      ),
      GoRoute(
        path: '/processing',
        builder: (context, state) {
          final input = state.extra;
          if (input is! ProcessingStickerInput) {
            return const _MissingDraftPage();
          }
          return ProcessingStickerPage(input: input);
        },
      ),
      GoRoute(
        path: '/review',
        builder: (context, state) {
          final draft = state.extra;
          if (draft is! StickerDraft) return const _MissingDraftPage();
          return StickerReviewPage(draft: draft);
        },
      ),
      GoRoute(
        path: '/editor',
        builder: (context, state) {
          final draft = state.extra;
          if (draft is! StickerDraft) return const _MissingDraftPage();
          return StickerEditorPage(draft: draft);
        },
      ),
      GoRoute(
        path: '/manual-crop',
        builder: (context, state) {
          final draft = state.extra;
          if (draft is! StickerDraft) return const _MissingDraftPage();
          return ManualCropPage(draft: draft);
        },
      ),
    ],
  );
});

class _MissingDraftPage extends StatelessWidget {
  const _MissingDraftPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sticker draft')),
      body: Center(
        child: FilledButton(
          onPressed: () => context.go('/'),
          child: const Text('Back to dashboard'),
        ),
      ),
    );
  }
}
