import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import 'photo_viewer.dart';

// Student discussion under a question's explanation, as on the website:
// comments with one level of replies ("@Name"), up to two photos each,
// 300 characters, delete (leaves "This comment was deleted."), and report.
// Only shown once the student has answered the question. On the phone it
// opens as a bottom sheet with the composer pinned above the keyboard.

/// "View discussion" link placed under an explanation.
class DiscussionButton extends StatelessWidget {
  const DiscussionButton({super.key, required this.questionId});
  final String questionId;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.only(top: 10),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: BrandColors.line))),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(0, 36)),
              onPressed: () => openDiscussion(context, questionId),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: const Text('View discussion'),
            ),
          ),
        ),
      );
}

Future<void> openDiscussion(BuildContext context, String questionId) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      builder: (_) => _DiscussionSheet(questionId: questionId),
    );

typedef _ReplyTarget = ({String threadId, String commentId, String name, bool mine});

class _DiscussionSheet extends StatefulWidget {
  const _DiscussionSheet({required this.questionId});
  final String questionId;

  @override
  State<_DiscussionSheet> createState() => _DiscussionSheetState();
}

class _DiscussionSheetState extends State<_DiscussionSheet> {
  late final Repository repo = context.read<AppState>().repo;
  CommentsPage? data;
  List<CommentThread> threads = [];
  int total = 0;
  String? error;
  bool locked = false;
  bool loadingMore = false;
  _ReplyTarget? replyTo;
  final expanded = <String>{};
  final scroll = ScrollController();
  final composerFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    scroll.dispose();
    composerFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final page = await repo.comments(widget.questionId);
      if (!mounted) return;
      setState(() {
        data = page;
        threads = [...page.threads];
        total = page.total;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          locked = e is DiscussionLocked;
          error = e is RepoException ? e.message : 'Couldn’t load the discussion.';
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (data?.nextCursor == null) return;
    setState(() => loadingMore = true);
    try {
      final page = await repo.comments(widget.questionId, cursor: data!.nextCursor);
      if (mounted) {
        setState(() {
          data = page;
          threads = [...threads, ...page.threads];
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Couldn’t load more comments.');
    } finally {
      if (mounted) setState(() => loadingMore = false);
    }
  }

  void _posted(CommentView c, String? parentId) {
    setState(() {
      total++;
      if (parentId == null) {
        threads.insert(0, CommentThread(comment: c));
      } else {
        threads.firstWhere((t) => t.comment.id == parentId).replies.add(c);
        expanded.add(parentId);
      }
      replyTo = null;
    });
    // New comments appear at the top.
    if (parentId == null && scroll.hasClients) scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  /// Deletes a comment; it stays in place as "This comment was deleted." Returns an error, if any.
  Future<String?> _delete(CommentView c) async {
    try {
      await repo.deleteComment(c.id);
    } catch (_) {
      return 'Couldn’t delete the comment. Please check your connection.';
    }
    if (!mounted) return null;
    setState(() {
      total = total > 0 ? total - 1 : 0;
      for (final t in threads) {
        if (t.comment.id == c.id) t.comment = t.comment.erased();
        final i = t.replies.indexWhere((r) => r.id == c.id);
        if (i >= 0) t.replies[i] = t.replies[i].erased();
      }
      if (replyTo?.commentId == c.id) replyTo = null;
    });
    return null;
  }

  void _reply(CommentThread t, CommentView c) {
    setState(() {
      replyTo = (threadId: t.comment.id, commentId: c.id, name: c.author, mine: c.mine);
      expanded.add(t.comment.id);
    });
    composerFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: height * 0.86,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(width: 36, height: 4, decoration: BoxDecoration(color: BrandColors.line, borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 6, 6),
              child: Row(
                children: [
                  const Icon(Icons.chat_bubble_outline_rounded, size: 19, color: BrandColors.brand900),
                  const SizedBox(width: 8),
                  Text('Discussion', style: serif(size: 21)),
                  if (data != null) Text('  ·  $total', style: const TextStyle(color: BrandColors.muted, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
            const Divider(),
            Expanded(child: _body()),
            if (data != null)
              _Composer(
                questionId: widget.questionId,
                replyTo: replyTo,
                focus: composerFocus,
                onCancelReply: () => setState(() => replyTo = null),
                onPosted: _posted,
              ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (data == null && error == null) {
      return const Center(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: BrandColors.brand700)),
          SizedBox(width: 10),
          Text('Loading comments…', style: TextStyle(color: BrandColors.muted)),
        ]),
      );
    }
    if (data == null && locked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(color: BrandColors.brand50, shape: BoxShape.circle),
              child: const Icon(Icons.lock_outline_rounded, color: BrandColors.brand700),
            ),
            const SizedBox(height: 14),
            Text(error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.45, color: BrandColors.brand900)),
          ]),
        ),
      );
    }
    if (data == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(error!, style: const TextStyle(color: BrandColors.wrong)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: _load, child: const Text('Try again')),
        ]),
      );
    }
    if (threads.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No comments yet. Be the first to share your approach.', textAlign: TextAlign.center, style: TextStyle(color: BrandColors.muted)),
        ),
      );
    }
    return ListView.separated(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      itemCount: threads.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 18),
      itemBuilder: (context, i) {
        if (i == threads.length) {
          return Column(children: [
            if (data!.nextCursor != null)
              TextButton(onPressed: loadingMore ? null : _loadMore, child: Text(loadingMore ? 'Loading…' : 'Load more comments')),
            if (error != null) Text(error!, style: const TextStyle(color: BrandColors.wrong, fontSize: 13)),
          ]);
        }
        final t = threads[i];
        final open = expanded.contains(t.comment.id) || replyTo?.threadId == t.comment.id;
        final n = t.replies.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CommentTile(
              key: ValueKey(t.comment.id),
              comment: t.comment,
              canDelete: t.comment.mine || data!.canModerate,
              onReply: () => _reply(t, t.comment),
              onDelete: () => _delete(t.comment),
            ),
            if (n > 0)
              Padding(
                padding: const EdgeInsets.only(left: 44, top: 6),
                child: InkWell(
                  onTap: () => setState(() {
                    if (open) {
                      expanded.remove(t.comment.id);
                      if (replyTo?.threadId == t.comment.id) replyTo = null;
                    } else {
                      expanded.add(t.comment.id);
                    }
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 24, height: 1, color: BrandColors.muted.withValues(alpha: 0.5)),
                      const SizedBox(width: 8),
                      Text(
                        open ? 'Hide replies' : 'View $n ${n == 1 ? 'reply' : 'replies'}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BrandColors.muted),
                      ),
                    ]),
                  ),
                ),
              ),
            if (open)
              Padding(
                padding: const EdgeInsets.only(left: 44, top: 10),
                child: Column(
                  children: [
                    for (final r in t.replies)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _CommentTile(
                          key: ValueKey(r.id),
                          comment: r,
                          small: true,
                          canDelete: r.mine || data!.canModerate,
                          onReply: () => _reply(t, r),
                          onDelete: () => _delete(r),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CommentTile extends StatefulWidget {
  const _CommentTile({super.key, required this.comment, required this.canDelete, required this.onReply, required this.onDelete, this.small = false});
  final CommentView comment;
  final bool canDelete;
  final bool small;
  final VoidCallback onReply;
  final Future<String?> Function() onDelete;

  @override
  State<_CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<_CommentTile> {
  bool reporting = false;
  late bool reported = widget.comment.reportedByMe;
  bool confirming = false;
  bool deleting = false;
  String? deleteError;

  CommentView get c => widget.comment;

  Future<void> _confirmDelete() async {
    setState(() {
      deleting = true;
      deleteError = null;
    });
    final err = await widget.onDelete();
    if (!mounted) return;
    setState(() {
      deleting = false;
      deleteError = err;
      if (err == null) confirming = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.small ? 28.0 : 34.0;
    if (c.deleted) {
      return Row(children: [
        Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(color: Color(0xFFF1F1F1), shape: BoxShape.circle),
          child: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFAAAAAA)),
        ),
        const SizedBox(width: 10),
        const Text(deletedCommentText, style: TextStyle(color: BrandColors.muted, fontStyle: FontStyle.italic, fontSize: 13.5)),
      ]);
    }
    const action = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BrandColors.muted);
    return Opacity(
      opacity: c.hidden ? 0.6 : 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(name: c.author, team: c.isTeam, size: size),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(c.author, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    if (c.isTeam) const _Badge('NEETORA TEAM', bg: BrandColors.brand700, fg: Colors.white),
                    if (c.hidden) const _Badge('HIDDEN', bg: Color(0xFFFDE8E8), fg: Color(0xFFB42318)),
                    Text(timeAgo(c.createdAt), style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
                  ],
                ),
                if (c.body.isNotEmpty || c.replyToName != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text.rich(
                      TextSpan(children: [
                        if (c.replyToName != null)
                          TextSpan(text: '@${c.replyToName} ', style: const TextStyle(fontWeight: FontWeight.w700, color: BrandColors.brand700)),
                        TextSpan(text: c.body),
                      ]),
                      style: const TextStyle(fontSize: 14, height: 1.45),
                    ),
                  ),
                if (c.images.isNotEmpty) _PhotoThumbs(images: c.images, author: c.author, small: widget.small),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _Action(label: 'Reply', style: action, onTap: widget.onReply),
                    if (widget.canDelete && !confirming)
                      _Action(
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        style: action,
                        onTap: () => setState(() {
                          reporting = false;
                          confirming = true;
                        }),
                      ),
                    if (!c.mine && !c.isTeam)
                      _Action(
                        label: reported ? 'Reported' : 'Report',
                        icon: Icons.flag_outlined,
                        style: reported ? action.copyWith(color: BrandColors.muted.withValues(alpha: 0.6)) : action,
                        onTap: reported ? null : () => setState(() => reporting = !reporting),
                      ),
                  ],
                ),
                if (confirming)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFFECACA))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Delete this comment? Everyone will see “$deletedCommentText” in its place.',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF991B1B))),
                        const SizedBox(height: 8),
                        Row(children: [
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: BrandColors.wrong, minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 14)),
                            onPressed: deleting ? null : _confirmDelete,
                            child: Text(deleting ? 'Deleting…' : 'Delete', style: const TextStyle(fontSize: 13)),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: deleting ? null : () => setState(() {
                              confirming = false;
                              deleteError = null;
                            }),
                            child: const Text('Cancel', style: TextStyle(fontSize: 13)),
                          ),
                        ]),
                        if (deleteError != null) Text(deleteError!, style: const TextStyle(fontSize: 12, color: BrandColors.wrong)),
                      ],
                    ),
                  ),
                if (reporting)
                  _ReportPicker(
                    commentId: c.id,
                    onDone: () => setState(() {
                      reporting = false;
                      reported = true;
                    }),
                    onCancel: () => setState(() => reporting = false),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.label, required this.style, this.icon, this.onTap});
  final String label;
  final TextStyle style;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.only(right: 16, top: 4, bottom: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 14, color: style.color), const SizedBox(width: 3)],
            Text(label, style: style),
          ]),
        ),
      );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.bg, required this.fg});
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
        child: Text(text, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: fg)),
      );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.team, required this.size});
  final String name;
  final bool team;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: team ? BrandColors.brand700 : BrandColors.brand100, shape: BoxShape.circle),
      child: Text(initials.isEmpty ? 'S' : initials,
          style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w800, color: team ? Colors.white : BrandColors.brand800)),
    );
  }
}

class _PhotoThumbs extends StatelessWidget {
  const _PhotoThumbs({required this.images, required this.author, required this.small});
  final List<CommentImage> images;
  final String author;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final sources = [for (final i in images) PhotoSource(url: i.url, bytes: i.bytes == null ? null : Uint8List.fromList(i.bytes!))];
    final h = small ? 84.0 : 100.0;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < sources.length; i++)
            GestureDetector(
              onTap: () => openPhotoViewer(context, sources, initial: i, label: 'Photo from $author'),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: h,
                  constraints: BoxConstraints(maxWidth: h * 1.4, minWidth: h * 0.6),
                  decoration: BoxDecoration(border: Border.all(color: BrandColors.line), borderRadius: BorderRadius.circular(10)),
                  child: Image(image: sources[i].provider, fit: BoxFit.cover, height: h, semanticLabel: 'Photo ${i + 1} from $author'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Inline "why are you reporting this?" chips under a comment.
class _ReportPicker extends StatefulWidget {
  const _ReportPicker({required this.commentId, required this.onDone, required this.onCancel});
  final String commentId;
  final VoidCallback onDone;
  final VoidCallback onCancel;

  @override
  State<_ReportPicker> createState() => _ReportPickerState();
}

class _ReportPickerState extends State<_ReportPicker> {
  bool pending = false;
  String? error;

  Future<void> _send(String reason) async {
    setState(() {
      pending = true;
      error = null;
    });
    try {
      await context.read<AppState>().repo.reportComment(widget.commentId, reason);
      widget.onDone();
    } catch (_) {
      if (mounted) {
        setState(() {
          pending = false;
          error = 'Couldn’t send your report. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 10),
        decoration: BoxDecoration(color: BrandColors.cream50, borderRadius: BorderRadius.circular(10), border: Border.all(color: BrandColors.line)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Expanded(child: Text('Why are you reporting this comment?', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
              IconButton(visualDensity: VisualDensity.compact, tooltip: 'Cancel report', onPressed: widget.onCancel, icon: const Icon(Icons.close_rounded, size: 18)),
            ]),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (key, label) in commentReportReasons)
                  ActionChip(
                    label: Text(label, style: const TextStyle(fontSize: 12.5, color: BrandColors.ink, fontWeight: FontWeight.w500)),
                    backgroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    onPressed: pending ? null : () => _send(key),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Only the Neetora team sees reports. The author isn’t told who reported them.', style: TextStyle(fontSize: 11.5, color: BrandColors.muted)),
            if (error != null) Text(error!, style: const TextStyle(fontSize: 12, color: BrandColors.wrong)),
          ],
        ),
      );
}

class _Composer extends StatefulWidget {
  const _Composer({required this.questionId, required this.replyTo, required this.focus, required this.onCancelReply, required this.onPosted});
  final String questionId;
  final _ReplyTarget? replyTo;
  final FocusNode focus;
  final VoidCallback onCancelReply;
  final void Function(CommentView c, String? parentId) onPosted;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final body = TextEditingController();
  final photos = <Uint8List>[];
  bool busy = false;
  bool preparing = false;
  String? error;

  int get room => commentMaxImages - photos.length;
  int get left => commentMaxChars - body.text.length;
  bool get canPost => !busy && !preparing && (body.text.trim().isNotEmpty || photos.isNotEmpty) && left >= 0;

  @override
  void initState() {
    super.initState();
    body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    body.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    setState(() {
      preparing = true;
      error = null;
    });
    try {
      final picker = ImagePicker();
      // Resized to 1600px and re-encoded as JPEG, like the website: small uploads, no location data.
      final files = source == ImageSource.camera
          ? [?await picker.pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 85)]
          : await picker.pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 85, limit: room > 1 ? room : null);
      if (files.isEmpty) return;
      if (files.length > room) {
        error = 'Up to $commentMaxImages photos per comment. To add more, post this and reply to your own comment.';
      }
      for (final f in files.take(room)) {
        photos.add(await f.readAsBytes());
      }
    } catch (_) {
      error = 'Couldn’t read that photo. Please use a JPG, PNG or WebP image.';
    } finally {
      if (mounted) setState(() => preparing = false);
    }
  }

  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (source != null) await _pick(source);
  }

  Future<void> _submit() async {
    if (!canPost) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final (c, parent) = await context.read<AppState>().repo.postComment(
            widget.questionId,
            body: body.text,
            images: [...photos],
            replyToId: widget.replyTo?.commentId,
          );
      body.clear();
      photos.clear();
      widget.focus.unfocus();
      widget.onPosted(c, parent);
    } on RepoException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Couldn’t post your comment. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.replyTo;
    final placeholder = r == null ? 'Share how you solved it, or ask a doubt…' : (r.mine ? 'Add more to your comment…' : 'Reply to ${r.name}…');
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: BrandColors.line))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (r != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4, left: 4),
              child: Row(children: [
                Expanded(
                  child: Text.rich(
                    r.mine
                        ? const TextSpan(text: 'Adding to your comment')
                        : TextSpan(children: [
                            const TextSpan(text: 'Replying to '),
                            TextSpan(text: '@${r.name}', style: const TextStyle(fontWeight: FontWeight.w700, color: BrandColors.brand700)),
                          ]),
                    style: const TextStyle(fontSize: 12.5, color: BrandColors.muted),
                  ),
                ),
                IconButton(visualDensity: VisualDensity.compact, tooltip: 'Cancel reply', onPressed: widget.onCancelReply, icon: const Icon(Icons.close_rounded, size: 18)),
              ]),
            ),
          if (photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 4, top: 4),
              child: Row(children: [
                for (var i = 0; i < photos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Stack(clipBehavior: Clip.none, children: [
                      ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(photos[i], width: 60, height: 60, fit: BoxFit.cover)),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: GestureDetector(
                          onTap: () => setState(() => photos.removeAt(i)),
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(color: BrandColors.ink, shape: BoxShape.circle),
                            child: Icon(Icons.close_rounded, size: 14, color: Colors.white, semanticLabel: 'Remove photo ${i + 1}'),
                          ),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
          TextField(
            controller: body,
            focusNode: widget.focus,
            maxLength: commentMaxChars,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: placeholder, counterText: '', isDense: true),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: BrandColors.muted, padding: const EdgeInsets.symmetric(horizontal: 6)),
                onPressed: room <= 0 || preparing || busy ? null : _choosePhoto,
                icon: preparing
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_photo_alternate_outlined, size: 20),
                label: Text(photos.isEmpty ? 'Photo' : 'Photo (${photos.length}/$commentMaxImages)', style: const TextStyle(fontSize: 13)),
              ),
              const Spacer(),
              Text('${body.text.length}/$commentMaxChars',
                  style: TextStyle(fontSize: 12, color: left <= 20 ? BrandColors.wrong : BrandColors.muted, fontWeight: left <= 20 ? FontWeight.w700 : FontWeight.w400)),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 18)),
                onPressed: canPost ? _submit : null,
                child: Text(busy ? 'Posting…' : (r != null ? 'Reply' : 'Post')),
              ),
            ],
          ),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 4, left: 4), child: Text(error!, style: const TextStyle(fontSize: 12.5, color: BrandColors.wrong))),
        ],
      ),
    );
  }
}

String timeAgo(DateTime t) {
  final s = DateTime.now().difference(t).inSeconds.clamp(0, 1 << 31);
  if (s < 60) return 'now';
  if (s < 3600) return '${s ~/ 60}m';
  if (s < 86400) return '${s ~/ 3600}h';
  if (s < 7 * 86400) return '${s ~/ 86400}d';
  if (s < 365 * 86400) return '${s ~/ (7 * 86400)}w';
  return fmtDate(t);
}
