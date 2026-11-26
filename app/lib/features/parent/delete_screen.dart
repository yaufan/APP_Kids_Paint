import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/art.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';

/// Parent mode: delete one picture (with the photo it was made from), or
/// one child with everything theirs (2.2.2, docs/safety-privacy.md 「好刪除」).
/// Every child's pictures are here, drafts too; each delete asks first.
class DeleteScreen extends ConsumerWidget {
  const DeleteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childrenProvider).value ?? const <Child>[];
    return Scaffold(
      backgroundColor: KidColors.parentBg,
      appBar: AppBar(
        backgroundColor: KidColors.parentBg,
        title: const Text(Strings.deleteSomeTitle, style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            const Text(Strings.deleteSomeHint, style: TextStyle(fontSize: 15, color: KidColors.inkSoft, height: 1.4)),
            const SizedBox(height: 12),
            // The only child stays: 「刪除所有資料」 starts everything afresh.
            for (final c in children) _ChildPictures(child: c, canDelete: children.length > 1),
          ]),
        ),
      ),
    );
  }
}

/// One child's pictures, and the button to delete the child.
class _ChildPictures extends ConsumerWidget {
  const _ChildPictures({required this.child, required this.canDelete});

  final Child child;
  final bool canDelete;

  static Future<bool> _sure(BuildContext context, String title, Widget content) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          content: content,
          actions: [
            TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text(Strings.cancel)),
            FilledButton(
              key: const ValueKey('delete-sure'),
              style: FilledButton.styleFrom(backgroundColor: KidColors.coralDark),
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text(Strings.delete),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _deletePicture(BuildContext context, WidgetRef ref, Artwork artwork) async {
    final sure = await _sure(
      context,
      Strings.deletePicture,
      Column(mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: _Thumb(artwork: artwork, size: 150)),
        const SizedBox(height: 12),
        const Text(Strings.deletePictureConfirm),
      ]),
    );
    if (!sure || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(artworkServiceProvider).delete(artwork);
    messenger.showSnackBar(const SnackBar(content: Text(Strings.deletedPicture)));
  }

  Future<void> _deleteChild(BuildContext context, WidgetRef ref) async {
    final sure = await _sure(context, Strings.deleteChild, Text(Strings.deleteChildConfirm(Strings.townOf(child.townName))));
    if (!sure || !context.mounted) return;
    // This card goes away with the child: the message is shown by the page.
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(artworkServiceProvider), children = ref.read(childRepositoryProvider);
    await service.deleteFilesOf(child.id);
    await children.delete(child.id);
    messenger.showSnackBar(const SnackBar(content: Text(Strings.deletedChild)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artworks = ref.watch(artworksProvider((childId: child.id, favoritesOnly: false))).value ?? const <Artwork>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0xFFECE7DD), offset: Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFFFF1DA), shape: BoxShape.circle),
            child: AnimalArt(child.avatar, size: 40),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(Strings.townOf(child.townName), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          if (canDelete)
            TextButton.icon(
              key: ValueKey('delete-child-${child.id}'),
              style: TextButton.styleFrom(foregroundColor: KidColors.coralDark),
              icon: const KidIcon('trash', size: 18, color: KidColors.coralDark),
              label: const Text(Strings.deleteChild),
              onPressed: () => _deleteChild(context, ref),
            ),
        ]),
        const SizedBox(height: 10),
        if (artworks.isEmpty)
          const Text(Strings.noPictures, style: TextStyle(fontSize: 15, color: KidColors.inkSoft))
        else
          GridView.count(
            crossAxisCount: (MediaQuery.sizeOf(context).width / 120).floor().clamp(3, 6),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (final a in artworks)
                Semantics(
                  button: true,
                  label: '${Strings.deletePicture}，${shortDate(a.createdAt)}',
                  excludeSemantics: true,
                  child: InkWell(
                    key: ValueKey('delete-pick-${a.id}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _deletePicture(context, ref, a),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: const Color(0xFFF6F2EA), borderRadius: BorderRadius.circular(14)),
                      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: _Thumb(artwork: a)),
                    ),
                  ),
                ),
            ],
          ),
      ]),
    );
  }
}

/// A picture's preview; a draft without one shows its lines.
class _Thumb extends ConsumerWidget {
  const _Thumb({required this.artwork, this.size});

  final Artwork artwork;
  final double? size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(artworkStoreProvider).open(artwork.folder);
    Widget blank(BuildContext _, Object _, StackTrace? _) => const ColoredBox(color: Colors.white);
    return Image(
      image: FileImage(files.thumbnail),
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Image(image: FileImage(files.lines), width: size, height: size, fit: BoxFit.cover, errorBuilder: blank),
    );
  }
}
