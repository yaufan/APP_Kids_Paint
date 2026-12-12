import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/art.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../app/version.dart';
import '../../core/db/database.dart';
import '../../core/places.dart';
import '../../core/play_time.dart';
import '../../core/providers.dart';
import 'parent_gate.dart';
import '../../core/repositories.dart';
import '../../core/sounds.dart';
import '../../core/town_time.dart';

/// Parent mode (behind the parent gate): children, time limit, the town's
/// places, privacy and data.
class ParentScreen extends ConsumerStatefulWidget {
  const ParentScreen({super.key});

  @override
  ConsumerState<ParentScreen> createState() => _ParentScreenState();
}

class _ParentScreenState extends ConsumerState<ParentScreen> {
  int? _minutes;

  /// Finished pictures not saved to the photo album yet; null while counting or saving.
  int? _waiting;

  @override
  void initState() {
    super.initState();
    ref.read(settingsRepositoryProvider).dailyMinutes().then((m) {
      if (mounted) setState(() => _minutes = m);
    });
    _countWaiting();
  }

  Future<void> _countWaiting() async {
    final n = await ref.read(albumExportProvider).waiting();
    if (mounted) setState(() => _waiting = n);
  }

  Future<void> _saveToAlbum() async {
    setState(() => _waiting = null);
    String message;
    try {
      final export = ref.read(albumExportProvider);
      final saved = await ParentOutside.during(export.saveNew);
      message = saved == null ? Strings.albumNotAllowed : Strings.savedToAlbum(saved);
    } on Exception {
      message = Strings.albumFailed; // the ones saved so far stay marked
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    await _countWaiting();
  }

  Future<void> _addChild(List<String> used) async {
    final free = animals.where((a) => !used.contains(a)).toList();
    if (free.isEmpty) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: KidColors.parentBg,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
            for (final a in free)
              Semantics(
                button: true,
                label: animalNames[a],
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => Navigator.of(sheet).pop(a),
                  child: Container(
                    width: 84,
                    height: 84,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                    child: AnimalArt(a, size: 64),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    if (picked != null) await ref.read(childRepositoryProvider).add(picked);
  }

  /// A child's town name and animal friend; [taken] are other children's animals.
  Future<void> _editChild(Child c, List<String> taken) async {
    final controller = TextEditingController(text: c.name ?? '');
    var avatar = c.avatar;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialog) => AlertDialog(
          title: const Text(Strings.editTown),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  autofocus: true,
                  maxLength: 8,
                  decoration: InputDecoration(labelText: Strings.townName, hintText: animalNames[avatar], counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              const Text(Strings.townSuffix, style: TextStyle(fontSize: 17)),
            ]),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (final a in animals.where((a) => a == c.avatar || !taken.contains(a)))
                Semantics(
                  button: true,
                  selected: a == avatar,
                  label: animalNames[a],
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => setDialog(() => avatar = a),
                    child: Container(
                      width: 58,
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: a == avatar ? const Color(0xFFFFE08A) : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: a == avatar ? KidColors.sunDark : KidColors.line, width: 2),
                      ),
                      child: AnimalArt(a, size: 44),
                    ),
                  ),
                ),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text(Strings.cancel)),
            FilledButton(onPressed: () => Navigator.of(dialog).pop(true), child: const Text(Strings.save)),
          ],
        ),
      ),
    );
    final name = controller.text;
    controller.dispose();
    if (saved == true) await ref.read(childRepositoryProvider).update(c.id, name: name, avatar: avatar);
  }

  Future<void> _rename(Place place) async {
    final controller = TextEditingController(text: place.label ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text(Strings.placeName),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: Strings.placeNameHint, prefixIcon: Padding(
            padding: const EdgeInsets.all(8),
            child: ArtSvg(Art.place(PlaceKind.byName(place.kind)), size: 28),
          )),
          onSubmitted: (v) => Navigator.of(dialog).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(), child: const Text(Strings.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialog).pop(controller.text), child: const Text(Strings.save)),
        ],
      ),
    );
    controller.dispose();
    if (name != null) await ref.read(placeRepositoryProvider).rename(place.id, name);
  }

  @override
  Widget build(BuildContext context) {
    final children = ref.watch(childrenProvider).value ?? const <Child>[];
    final child = ref.watch(currentChildProvider).value;
    final places = child == null ? const <Place>[] : ref.watch(placesProvider(child.id)).value ?? const [];
    final minutes = _minutes;

    Widget card(String title, List<Widget> body) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [BoxShadow(color: Color(0xFFECE7DD), offset: Offset(0, 2))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 14, color: KidColors.inkSoft)),
            const SizedBox(height: 6),
            ...body,
          ]),
        );

    Widget row(Widget leading, String text, {Key? key, VoidCallback? onTap, Color color = KidColors.ink, Widget? trailing}) => InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 54,
            child: Row(children: [
              leading,
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: TextStyle(fontSize: 17, color: color))),
              trailing ?? (onTap == null ? const SizedBox.shrink() : const KidIcon('chevron', size: 20, color: Color(0xFFB9B2A4))),
            ]),
          ),
        );

    return Scaffold(
      backgroundColor: KidColors.parentBg,
      appBar: AppBar(
        backgroundColor: KidColors.parentBg,
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          ArtSvg(Art.logo, size: 30),
          SizedBox(width: 8),
          Text(Strings.parentMode, style: TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            card(Strings.children, [
              for (final c in children)
                row(
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Color(0xFFFFF1DA), shape: BoxShape.circle),
                    child: AnimalArt(c.avatar, size: 40),
                  ),
                  Strings.townOf(c.townName),
                  onTap: () => _editChild(c, [for (final o in children) if (o.id != c.id) o.avatar]),
                ),
              if (children.length < animals.length)
                row(const KidIcon('plus', size: 22, color: KidColors.skyDark), Strings.addChild,
                    color: KidColors.skyDark, onTap: () => _addChild([for (final c in children) c.avatar]), trailing: const SizedBox.shrink()),
            ]),
            card(Strings.dailyLimit, [
              if (minutes != null)
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  // Five fit across a small phone only without the extra padding.
                  style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 4)),
                  segments: [
                    for (final m in [15, 30, 45, 60]) ButtonSegment(value: m, label: Text(Strings.minutes(m))),
                    const ButtonSegment(value: SettingsRepository.noLimit, label: Text(Strings.noLimit)),
                  ],
                  selected: {minutes},
                  onSelectionChanged: (s) async {
                    setState(() => _minutes = s.first);
                    await ref.read(settingsRepositoryProvider).setDailyMinutes(s.first);
                    await ref.read(playTimeProvider.notifier).reload();
                  },
                ),
              const SizedBox(height: 8),
              const Text(Strings.dailyLimitHint, style: TextStyle(fontSize: 14, color: KidColors.inkSoft)),
              const SizedBox(height: 6),
            ]),
            card(Strings.dayCycle, [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in DayCycle.values)
                  ChoiceChip(
                    key: ValueKey('cycle-${c.name}'),
                    label: Text(Strings.dayCycleName(c.name)),
                    selected: ref.watch(dayCycleProvider) == c,
                    onSelected: (_) => ref.read(dayCycleProvider.notifier).set(c),
                  ),
              ]),
              const SizedBox(height: 8),
              const Text(Strings.dayCycleHint, style: TextStyle(fontSize: 14, color: KidColors.inkSoft)),
              const SizedBox(height: 6),
            ]),
            card(Strings.ourPlaces, [
              const Text(Strings.ourPlacesHint, style: TextStyle(fontSize: 14, color: KidColors.inkSoft)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in places)
                  ActionChip(
                    avatar: ArtSvg(Art.place(PlaceKind.byName(p.kind)), size: 26),
                    label: Text(p.label ?? PlaceKind.byName(p.kind).label),
                    backgroundColor: const Color(0xFFF6F2EA),
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    onPressed: () => _rename(p),
                  ),
              ]),
              const SizedBox(height: 6),
            ]),
            card(Strings.keepArt, [
              const Text(Strings.keepArtHint, style: TextStyle(fontSize: 14, color: KidColors.inkSoft)),
              row(
                const KidIcon('download', size: 22, color: KidColors.skyDark),
                _waiting == null ? Strings.savingToAlbum : Strings.saveToAlbum(_waiting!),
                color: KidColors.skyDark,
                onTap: _waiting == null || _waiting == 0 ? null : _saveToAlbum,
              ),
              row(
                const KidIcon('share', size: 22, color: KidColors.skyDark),
                Strings.shareArtRow,
                key: const ValueKey('share-row'),
                color: KidColors.skyDark,
                onTap: () => context.push('/parent/share'),
              ),
              row(
                const KidIcon('mail', size: 22, color: KidColors.skyDark),
                Strings.notesRow,
                key: const ValueKey('notes-row'),
                color: KidColors.skyDark,
                onTap: () => context.push('/parent/notes'),
              ),
              row(
                const KidIcon('printer', size: 22, color: KidColors.skyDark),
                Strings.printRow,
                key: const ValueKey('print-row'),
                color: KidColors.skyDark,
                onTap: () => context.push('/parent/print'),
              ),
            ]),
            card(Strings.voices, [
              // Its own Material: the card's white background would hide the tile's ink.
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(Strings.creatureVoices, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  subtitle: const Text(Strings.creatureVoicesHint, style: TextStyle(fontSize: 14, color: KidColors.inkSoft)),
                  value: ref.watch(voiceOnProvider),
                  onChanged: (on) => ref.read(voiceOnProvider.notifier).set(on),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  key: const ValueKey('sound-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(Strings.soundEffects, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  subtitle: const Text(Strings.soundEffectsHint, style: TextStyle(fontSize: 14, color: KidColors.inkSoft)),
                  value: ref.watch(soundOnProvider),
                  onChanged: (on) => ref.read(soundOnProvider.notifier).set(on),
                ),
              ),
              const SizedBox(height: 6),
              const Text(Strings.background, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in Background.values)
                  ChoiceChip(
                    key: ValueKey('background-${b.name}'),
                    label: Text(Strings.backgroundName(b.name)),
                    selected: ref.watch(backgroundProvider) == b,
                    onSelected: ref.watch(soundOnProvider) ? (_) => ref.read(backgroundProvider.notifier).set(b) : null,
                  ),
              ]),
              const SizedBox(height: 8),
              const Text(Strings.backgroundHint, style: TextStyle(fontSize: 14, color: KidColors.inkSoft)),
              const SizedBox(height: 6),
            ]),
            card(Strings.other, [
              row(const KidIcon('shield', size: 22, color: KidColors.grassDark), Strings.privacy, onTap: () => context.push('/parent/privacy')),
              row(const KidIcon('info', size: 22, color: KidColors.inkSoft), Strings.licenses,
                  onTap: () => showLicensePage(context: context, applicationName: Strings.appName, applicationVersion: appVersionLabel)),
              row(const KidIcon('clock', size: 22, color: KidColors.inkSoft), Strings.version(appVersionLabel)),
            ]),
          ]),
        ),
      ),
    );
  }
}
