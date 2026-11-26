import 'models.dart';

// Sample discussion so the comment section has something to show before the
// API exists. Same for a given question every launch.

const _names = ['Riya Verma', 'Arjun Nair', 'Sneha Patil', 'Kabir Singh', 'Meera Iyer', 'Rohan Das', 'Ishita Rao', 'Aman Gupta'];

const _openers = [
  'Got this wrong the first time. The explanation makes it clear now.',
  'Is there a quicker way to do these? It took me almost two minutes.',
  'This line is straight from NCERT. Worth reading the chapter summary again.',
  'I ruled out the two extreme options first, then it was easy.',
  'Can someone explain why option D is wrong here?',
  'Made a short note of this one. Same idea came in a test last month.',
];

const _replies = [
  'Same doubt here.',
  'Write the formula first, then put the values in. Saves time.',
  'Check the units. That is where most people slip on this one.',
  'Thanks, this helped.',
];

const _teamReply = 'Good question. Read the last line of the explanation again; it covers exactly this case.';

List<CommentThread> seedComments(String questionId, DateTime now) {
  final seed = questionId.codeUnits.fold<int>(0, (a, c) => a * 31 + c) & 0x7fffffff;
  final count = seed % 4; // 0–3 threads
  final threads = <CommentThread>[];
  for (var i = 0; i < count; i++) {
    final author = _names[(seed + i * 3) % _names.length];
    final t = CommentThread(
      comment: CommentView(
        id: '$questionId-c$i',
        author: author,
        body: _openers[(seed + i) % _openers.length],
        createdAt: now.subtract(Duration(hours: 3 + i * 26 + seed % 40)),
      ),
    );
    final replyCount = (seed >> (i + 2)) % 3;
    for (var j = 0; j < replyCount; j++) {
      final team = j == 0 && (seed + i) % 3 == 0;
      t.replies.add(CommentView(
        id: '$questionId-c$i-r$j',
        author: team ? 'BYD Education' : _names[(seed + i + j + 1) % _names.length],
        isTeam: team,
        body: team ? _teamReply : _replies[(seed + j) % _replies.length],
        createdAt: now.subtract(Duration(hours: 2 + i * 20 - j)),
        replyToName: author,
      ));
    }
    threads.add(t);
  }
  // One deleted comment on some questions, as students will see it.
  if (count > 1 && seed % 2 == 0) {
    threads.add(CommentThread(
      comment: CommentView(id: '$questionId-del', author: '', body: '', createdAt: now.subtract(const Duration(days: 4)), deleted: true),
    ));
  }
  return threads;
}
