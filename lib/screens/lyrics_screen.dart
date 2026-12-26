import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/amoled_theme.dart';
import '../core/utils/formatters.dart';
import '../core/utils/lrc_parser.dart';
import '../models/lyrics.dart';
import '../models/track.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../services/lyrics_service.dart';

class LyricsScreen extends StatefulWidget {
  final Track track;

  const LyricsScreen({super.key, required this.track});

  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  LyricsDocument? _doc;
  bool _loading = true;
  bool _editing = false;
  bool _autoScroll = true;
  int _lastActiveIdx = -2;
  final TextEditingController _editorCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLyrics();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _editorCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics() async {
    setState(() => _loading = true);
    final lyricsService = context.read<LyricsService>();
    final defaultOffset = context.read<SettingsProvider>().settings.defaultLyricsOffsetMs;
    final loaded = await lyricsService.loadForTrack(
      widget.track,
      defaultOffsetMs: defaultOffset,
    );
    if (!mounted) return;
    setState(() {
      _doc = loaded;
      _editorCtrl.text = loaded?.rawText ?? '';
      _loading = false;
      _lastActiveIdx = -2;
    });
  }

  Future<void> _importLrcFile() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Import .LRC or .TXT Lyrics',
        type: FileType.custom,
        allowedExtensions: const ['lrc', 'txt'],
      );
      if (file == null || !mounted) return;
      final lyricsService = context.read<LyricsService>();
      final bytes = await file.readAsBytes();
      final raw = utf8.decode(bytes, allowMalformed: true);
      if (raw.trim().isEmpty) return;

      final saved = await lyricsService
          .saveCustomLyrics(widget.track, raw, offsetMs: _doc?.offsetMs ?? 0);
      if (!mounted) return;
      setState(() {
        _doc = saved;
        _editorCtrl.text = saved.rawText;
        _editing = false;
        _lastActiveIdx = -2;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported lyrics from "${file.name}"')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not import lyrics: $e')),
        );
      }
    }
  }

  Future<void> _saveEditor() async {
    final text = _editorCtrl.text.trim();
    final service = context.read<LyricsService>();
    if (text.isEmpty) {
      await service.deleteCustomLyrics(widget.track.id);
      await _loadLyrics();
      setState(() => _editing = false);
      return;
    }
    final saved = await service.saveCustomLyrics(
      widget.track,
      text,
      offsetMs: _doc?.offsetMs ?? 0,
    );
    if (!mounted) return;
    setState(() {
      _doc = saved;
      _editing = false;
      _lastActiveIdx = -2;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lyrics saved offline')),
    );
  }

  Future<void> _adjustOffset(int deltaMs) async {
    final current = _doc;
    if (current == null) return;
    final next = (current.offsetMs + deltaMs).clamp(-15000, 15000);
    await context.read<LyricsService>().saveOffset(widget.track.id, next);
    if (!mounted) return;
    setState(() {
      _doc = current.copyWith(offsetMs: next);
      _lastActiveIdx = -2;
    });
  }

  void _stampCurrentTimestamp() {
    final player = context.read<PlayerProvider>();
    final stamp = Formatters.lrcTimestamp(player.position);
    final sel = _editorCtrl.selection;
    final text = _editorCtrl.text;
    final insertAt = sel.isValid ? sel.start : text.length;
    final lineStart = text.lastIndexOf('\n', (insertAt - 1).clamp(0, text.length));
    final pos = lineStart == -1 ? 0 : lineStart + 1;
    final updated = '${text.substring(0, pos)}$stamp${text.substring(pos)}';
    _editorCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: pos + stamp.length),
    );
  }

  void _scrollToActive(int idx) {
    if (!_autoScroll || !_scrollCtrl.hasClients || idx < 0) return;
    if (idx == _lastActiveIdx) return;
    _lastActiveIdx = idx;
    final target = (idx * 54.0 - 160.0).clamp(0.0, _scrollCtrl.position.maxScrollExtent);
    _scrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final settingsProv = context.watch<SettingsProvider>();
    final fontSize = settingsProv.settings.lyricsFontSize;
    final accent = Theme.of(context).colorScheme.primary;
    final isSameTrack = player.currentTrack?.id == widget.track.id;

    final activeIdx = (_doc != null && _doc!.isSynced && isSameTrack)
        ? LrcParser.activeLineIndex(_doc!, player.position)
        : -1;

    if (!_editing && activeIdx >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive(activeIdx));
    }

    return Scaffold(
      backgroundColor: AmoledTheme.pitchBlack,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              _doc != null
                  ? '${_doc!.isSynced ? "Synced" : "Plain"} • ${_doc!.source.displayLabel}'
                  : widget.track.artist,
              style: const TextStyle(
                fontSize: 11.5,
                color: AmoledTheme.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Import .LRC / .TXT file',
            onPressed: _importLrcFile,
            icon: const Icon(Icons.file_upload_outlined),
          ),
          IconButton(
            tooltip: _editing ? 'Cancel editing' : 'Edit lyrics',
            onPressed: () {
              setState(() {
                _editing = !_editing;
                if (_editing) _editorCtrl.text = _doc?.rawText ?? '';
              });
            },
            icon: Icon(_editing ? Icons.close_rounded : Icons.edit_note_rounded),
          ),
          if (_doc?.source == LyricsSource.userCustom && !_editing)
            IconButton(
              tooltip: 'Revert saved lyrics',
              onPressed: () async {
                await context.read<LyricsService>().deleteCustomLyrics(widget.track.id);
                await _loadLyrics();
              },
              icon: const Icon(Icons.restore_rounded),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _editing
              ? _buildEditor(accent, isSameTrack, player)
              : (_doc == null || _doc!.isEmpty)
                  ? _buildEmptyState(accent)
                  : Column(
                      children: [
                        // Controls strip: sync offset & font size
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: const BoxDecoration(
                            color: AmoledTheme.surfaceLowest,
                            border: Border(bottom: BorderSide(color: AmoledTheme.hairline)),
                          ),
                          child: Row(
                            children: [
                              if (_doc!.isSynced) ...[
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Delay -200ms',
                                  onPressed: () => _adjustOffset(-200),
                                  icon: const Icon(Icons.remove_circle_outline_rounded, size: 19),
                                ),
                                Text(
                                  '${_doc!.offsetMs >= 0 ? "+" : ""}${_doc!.offsetMs}ms',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: accent,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Advance +200ms',
                                  onPressed: () => _adjustOffset(200),
                                  icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                                ),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: _autoScroll ? 'Auto-scroll on' : 'Auto-scroll off',
                                  onPressed: () => setState(() => _autoScroll = !_autoScroll),
                                  icon: Icon(
                                    Icons.vertical_align_center_rounded,
                                    size: 19,
                                    color: _autoScroll ? accent : AmoledTheme.textMuted,
                                  ),
                                ),
                              ] else
                                const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Smaller text',
                                onPressed: () => settingsProv.update(
                                  (s) => s.copyWith(lyricsFontSize: (s.lyricsFontSize - 2).clamp(14, 30)),
                                ),
                                icon: const Icon(Icons.text_decrease_rounded, size: 19),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Larger text',
                                onPressed: () => settingsProv.update(
                                  (s) => s.copyWith(lyricsFontSize: (s.lyricsFontSize + 2).clamp(14, 30)),
                                ),
                                icon: const Icon(Icons.text_increase_rounded, size: 19),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.builder(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(24, 32, 24, 120),
                            itemCount: _doc!.lines.length,
                            itemBuilder: (ctx, i) {
                              final line = _doc!.lines[i];
                              final isActive = i == activeIdx;
                              final isPast = activeIdx >= 0 && i < activeIdx;
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: (line.timestamp != null && isSameTrack)
                                    ? () => player.seek(line.timestamp!)
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: AnimatedDefaultTextStyle(
                                          duration: const Duration(milliseconds: 200),
                                          style: TextStyle(
                                            fontSize: isActive ? fontSize + 2 : fontSize,
                                            fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                                            height: 1.35,
                                            color: isActive
                                                ? accent
                                                : isPast
                                                    ? AmoledTheme.textMuted
                                                    : AmoledTheme.textPrimary.withValues(
                                                        alpha: _doc!.isSynced ? 0.65 : 0.92,
                                                      ),
                                          ),
                                          child: Text(line.text.isEmpty ? '♪' : line.text),
                                        ),
                                      ),
                                      if (line.timestamp != null && isActive)
                                        Padding(
                                          padding: const EdgeInsets.only(left: 10),
                                          child: Text(
                                            Formatters.duration(line.timestamp!),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: accent.withValues(alpha: 0.75),
                                              fontFeatures: const [FontFeature.tabularFigures()],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
    );
  }

  Widget _buildEditor(Color accent, bool isSameTrack, PlayerProvider player) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Paste plain lyrics or LRC ([00:12.34]Line). Use Stamp to insert live playback time.',
                  style: TextStyle(fontSize: 12, color: AmoledTheme.textSecondary),
                ),
              ),
              if (isSameTrack) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _stampCurrentTimestamp,
                  icon: const Icon(Icons.timer_outlined, size: 17),
                  label: Text(Formatters.duration(player.position)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: TextField(
              controller: _editorCtrl,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(fontSize: 14.5, height: 1.5, fontFamily: 'monospace'),
              decoration: const InputDecoration(
                hintText: '[00:00.00]Start typing or paste lyrics here…',
                alignLabelWithHint: true,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: _saveEditor,
              icon: const Icon(Icons.save_rounded),
              label: const Text('Save Lyrics Offline'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(Color accent) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lyrics_outlined, size: 54, color: accent.withValues(alpha: 0.55)),
            const SizedBox(height: 14),
            const Text(
              'No offline lyrics found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Obsidian Audio automatically checks saved lyrics, sidecar .lrc/.txt files next to your music, and embedded ID3v2 / FLAC / MP4 tags.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AmoledTheme.textSecondary, height: 1.45),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _importLrcFile,
                  icon: const Icon(Icons.file_upload_outlined),
                  label: const Text('Import .LRC / .TXT'),
                ),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _editing = true),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Write / Paste Lyrics'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
