import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Linguistic categories assigned to detected learner differences.
enum MistakeCategory {
  missingWord,
  extraWord,
  wordOrder,
  articleError,
  tenseOrCopula,
  spelling,
  exactMatch,
}

/// A single localized diagnostic insight produced by [MistakeDiffEngine].
final class MistakeInsight extends Equatable {
  const MistakeInsight({
    required this.category,
    required this.token,
    required this.explanationEn,
    required this.explanationUr,
    Map<String, String> extraLocalizations = const <String, String>{},
  }) : _extraLocalizations = extraLocalizations;

  /// Category of the detected difference.
  final MistakeCategory category;

  /// Highlighted word or token pair associated with the insight.
  final String token;

  /// Concise English coaching explanation.
  final String explanationEn;

  /// Concise Urdu (Nastaliq) coaching explanation.
  final String explanationUr;

  final Map<String, String> _extraLocalizations;

  /// Returns the explanation in [langCode], falling back to Urdu or English.
  String explanationForLang(String langCode) {
    final normalized = _normalizeLang(langCode);
    if (normalized == 'en') {
      return explanationEn;
    }
    if (normalized == 'ur') {
      return explanationUr;
    }
    final localized = _extraLocalizations[normalized];
    if (localized != null && localized.trim().isNotEmpty) {
      return localized;
    }
    return explanationUr.isNotEmpty ? explanationUr : explanationEn;
  }

  static String _normalizeLang(String langCode) {
    final lower = langCode.trim().toLowerCase();
    final sep = lower.indexOf(RegExp('[-_]'));
    return sep > 0 ? lower.substring(0, sep) : lower;
  }

  @override
  List<Object?> get props => <Object?>[
    category,
    token,
    explanationEn,
    explanationUr,
    _extraLocalizations,
  ];
}

/// Complete offline diff analysis comparing an attempt against a target sentence.
final class MistakeDiffResult extends Equatable {
  const MistakeDiffResult({
    required this.expected,
    required this.attempt,
    required this.insights,
    required this.summaryEn,
    required this.summaryUr,
  });

  /// Target English sentence.
  final String expected;

  /// Learner's attempted English sentence.
  final String attempt;

  /// Ordered diagnostic insights explaining differences (or exact match).
  final List<MistakeInsight> insights;

  /// Overall summary in English.
  final String summaryEn;

  /// Overall summary in Urdu (Nastaliq).
  final String summaryUr;

  /// Returns `true` when no errors were found and the attempt matched.
  bool get isExactMatch =>
      insights.isNotEmpty &&
      insights.every(
        (insight) => insight.category == MistakeCategory.exactMatch,
      );

  /// Returns the summary tailored for [langCode] (`en`, `ur`, etc.).
  String summaryForLang(String langCode) {
    final normalized = MistakeInsight._normalizeLang(langCode);
    if (normalized == 'en') {
      return summaryEn;
    }
    return summaryUr.isNotEmpty ? summaryUr : summaryEn;
  }

  @override
  List<Object?> get props => <Object?>[
    expected,
    attempt,
    insights,
    summaryEn,
    summaryUr,
  ];
}

/// Pure-Dart offline mistake analyzer tailored for Urdu-to-English learners.
///
/// Aligns an attempted English sentence against an expected target sentence and
/// classifies missing/extra words, SOV->SVO word-order swaps, article omissions
/// or swaps (`a`/`an`/`the`), copula/tense mismatches, and near-miss typos.
abstract final class MistakeDiffEngine {
  static const Set<String> _articles = <String>{'a', 'an', 'the'};

  static const Set<String> _copulaAndAuxiliaries = <String>{
    'am',
    'is',
    'are',
    'was',
    'were',
    'be',
    'been',
    'being',
    'do',
    'does',
    'did',
    'has',
    'have',
    'had',
    'will',
    'would',
    'can',
    'could',
    'shall',
    'should',
  };

  static const Map<String, String> _irregularBaseMap = <String, String>{
    'am': 'be',
    'is': 'be',
    'are': 'be',
    'was': 'be',
    'were': 'be',
    'been': 'be',
    'being': 'be',
    'does': 'do',
    'did': 'do',
    'done': 'do',
    'has': 'have',
    'had': 'have',
    'having': 'have',
    'went': 'go',
    'gone': 'go',
    'goes': 'go',
    'going': 'go',
    'took': 'take',
    'taken': 'take',
    'takes': 'take',
    'taking': 'take',
    'ate': 'eat',
    'eaten': 'eat',
    'eats': 'eat',
    'eating': 'eat',
    'came': 'come',
    'comes': 'come',
    'coming': 'come',
    'saw': 'see',
    'seen': 'see',
    'sees': 'see',
    'seeing': 'see',
    'made': 'make',
    'makes': 'make',
    'making': 'make',
    'said': 'say',
    'says': 'say',
    'saying': 'say',
    'drank': 'drink',
    'drunk': 'drink',
    'drinks': 'drink',
    'drinking': 'drink',
    'wrote': 'write',
    'written': 'write',
    'writes': 'write',
    'writing': 'write',
    'read': 'read',
    'reads': 'read',
    'reading': 'read',
    'spoke': 'speak',
    'spoken': 'speak',
    'speaks': 'speak',
    'speaking': 'speak',
    'bought': 'buy',
    'buys': 'buy',
    'buying': 'buy',
    'gave': 'give',
    'given': 'give',
    'gives': 'give',
    'giving': 'give',
  };

  static final RegExp _tokenPattern = RegExp("[A-Za-z0-9]+(?:'[A-Za-z0-9]+)?");

  /// Analyzes [attempt] against [expected] and returns bilingual insights.
  static MistakeDiffResult analyze({
    required String expected,
    required String attempt,
    String nativeLang = 'ur',
  }) {
    final cleanExpected = expected.trim();
    final cleanAttempt = attempt.trim();
    final expectedTokens = _tokenize(cleanExpected);
    final attemptTokens = _tokenize(cleanAttempt);

    if (expectedTokens.isEmpty && attemptTokens.isEmpty) {
      return MistakeDiffResult(
        expected: cleanExpected,
        attempt: cleanAttempt,
        insights: const <MistakeInsight>[
          MistakeInsight(
            category: MistakeCategory.exactMatch,
            token: '',
            explanationEn: 'Enter both a target sentence and your attempt.',
            explanationUr: 'موازنہ کرنے کے لیے ہدف اور اپنا جملہ دونوں لکھیں۔',
          ),
        ],
        summaryEn: 'Enter a target sentence and your attempt to compare.',
        summaryUr: 'موازنہ کرنے کے لیے ہدف جملہ اور اپنی کوشش درج کریں۔',
      );
    }

    if (_listsEqual(expectedTokens, attemptTokens)) {
      return MistakeDiffResult(
        expected: cleanExpected,
        attempt: cleanAttempt,
        insights: <MistakeInsight>[
          MistakeInsight(
            category: MistakeCategory.exactMatch,
            token: cleanExpected,
            explanationEn:
                'Exact match! Your grammar, word order, and spelling are spot on.',
            explanationUr:
                'بالکل درست! آپ کی گرامر، الفاظ کی ترتیب اور املا بالکل صحیح ہیں۔',
          ),
        ],
        summaryEn: 'Perfect match! No mistakes detected.',
        summaryUr: 'شاندار! آپ کا جملہ بالکل درست ہے۔',
      );
    }

    if (attemptTokens.isEmpty) {
      final insights = expectedTokens
          .map(_buildMissingInsight)
          .toList(growable: false);
      return MistakeDiffResult(
        expected: cleanExpected,
        attempt: cleanAttempt,
        insights: insights,
        summaryEn: 'Your attempt is empty. Try writing the target sentence.',
        summaryUr: 'آپ نے ابھی کچھ نہیں لکھا۔ ہدف جملہ لکھنے کی کوشش کریں۔',
      );
    }

    final segments = _alignTokens(expectedTokens, attemptTokens);
    final insights = <MistakeInsight>[];

    // Collect unmatched indices across segments so we can spot global swaps
    // before emitting missing/extra insights.
    final unmatchedExpected = <_IndexedToken>[];
    final unmatchedAttempt = <_IndexedToken>[];

    for (final segment in segments) {
      if (segment.isMatch) {
        continue;
      }
      for (var i = 0; i < segment.expectedSlice.length; i++) {
        unmatchedExpected.add(
          _IndexedToken(
            index: segment.expectedStart + i,
            token: segment.expectedSlice[i],
          ),
        );
      }
      for (var i = 0; i < segment.attemptSlice.length; i++) {
        unmatchedAttempt.add(
          _IndexedToken(
            index: segment.attemptStart + i,
            token: segment.attemptSlice[i],
          ),
        );
      }
    }

    // 1. Detect word-order swaps (same word appearing in both unmatched pools).
    final usedExpected = <int>{};
    final usedAttempt = <int>{};

    for (var ei = 0; ei < unmatchedExpected.length; ei++) {
      final expItem = unmatchedExpected[ei];
      for (var ai = 0; ai < unmatchedAttempt.length; ai++) {
        if (usedAttempt.contains(ai)) {
          continue;
        }
        final attItem = unmatchedAttempt[ai];
        if (expItem.token == attItem.token) {
          usedExpected.add(ei);
          usedAttempt.add(ai);

          final looksLikeSovEndVerb =
              _isLikelyVerb(expItem.token) &&
                  attItem.index > expItem.index &&
                  attItem.index >= attemptTokens.length - 2 ||
              (!_isLikelyVerb(expItem.token) &&
                  attItem.index < expItem.index &&
                  attemptTokens.isNotEmpty &&
                  _isLikelyVerb(attemptTokens.last));

          insights.add(
            MistakeInsight(
              category: MistakeCategory.wordOrder,
              token: expItem.token,
              explanationEn: looksLikeSovEndVerb
                  ? 'Word order: English uses Subject + Verb + Object (SVO), '
                        'not verb-at-end like Urdu. Move "${expItem.token}" '
                        'to its natural English position.'
                  : 'Word order: "${expItem.token}" is in the wrong position. '
                        'Check Subject + Verb + Object order.',
              explanationUr: looksLikeSovEndVerb
                  ? 'الفاظ کی ترتیب: انگریزی میں فاعل + فعل + مفعول (SVO) ترتیب ہوتی ہے، '
                        'اردو کی طرح فعل آخر میں نہیں آتا۔ "${expItem.token}" کو درست جگہ پر رکھیں۔'
                  : 'الفاظ کی ترتیب: "${expItem.token}" کی جگہ درست نہیں ہے۔ '
                        'انگریزی میں فاعل + فعل + مفعول کی ترتیب دیکھیں۔',
            ),
          );
          break;
        }
      }
    }

    // 2. Pair up local substitutions within each unmatched segment first.
    for (final segment in segments) {
      if (segment.isMatch) {
        continue;
      }
      final segExp = <_PoolEntry>[];
      final segAtt = <_PoolEntry>[];
      for (var i = 0; i < unmatchedExpected.length; i++) {
        if (usedExpected.contains(i)) {
          continue;
        }
        final item = unmatchedExpected[i];
        if (item.index >= segment.expectedStart &&
            item.index < segment.expectedStart + segment.expectedSlice.length) {
          segExp.add(_PoolEntry(poolIndex: i, token: item));
        }
      }
      for (var i = 0; i < unmatchedAttempt.length; i++) {
        if (usedAttempt.contains(i)) {
          continue;
        }
        final item = unmatchedAttempt[i];
        if (item.index >= segment.attemptStart &&
            item.index < segment.attemptStart + segment.attemptSlice.length) {
          segAtt.add(_PoolEntry(poolIndex: i, token: item));
        }
      }

      final pairCount = math.min(segExp.length, segAtt.length);
      for (var k = 0; k < pairCount; k++) {
        final eEntry = segExp[k];
        final aEntry = segAtt[k];
        final paired = _classifySubstitution(
          expectedWord: eEntry.token.token,
          attemptWord: aEntry.token.token,
          expectedTokens: expectedTokens,
          expectedIndex: eEntry.token.index,
        );
        if (paired != null) {
          usedExpected.add(eEntry.poolIndex);
          usedAttempt.add(aEntry.poolIndex);
          insights.add(paired);
        }
      }
    }

    // 3. Emit remaining missing expected words (articles, copulas, or missingWord).
    for (var i = 0; i < unmatchedExpected.length; i++) {
      if (usedExpected.contains(i)) {
        continue;
      }
      insights.add(_buildMissingInsight(unmatchedExpected[i].token));
    }

    // 4. Emit remaining extra attempt words (extra articles or extraWord).
    for (var i = 0; i < unmatchedAttempt.length; i++) {
      if (usedAttempt.contains(i)) {
        continue;
      }
      insights.add(_buildExtraInsight(unmatchedAttempt[i].token));
    }

    final summaryEn = _buildSummaryEn(insights, nativeLang: nativeLang);
    final summaryUr = _buildSummaryUr(insights);

    return MistakeDiffResult(
      expected: cleanExpected,
      attempt: cleanAttempt,
      insights: insights,
      summaryEn: summaryEn,
      summaryUr: summaryUr,
    );
  }

  static MistakeInsight? _classifySubstitution({
    required String expectedWord,
    required String attemptWord,
    required List<String> expectedTokens,
    required int expectedIndex,
  }) {
    if (_articles.contains(expectedWord) && _articles.contains(attemptWord)) {
      final nextWord = expectedIndex + 1 < expectedTokens.length
          ? expectedTokens[expectedIndex + 1]
          : '';
      return MistakeInsight(
        category: MistakeCategory.articleError,
        token: '$attemptWord → $expectedWord',
        explanationEn: expectedWord == 'an' && nextWord.isNotEmpty
            ? 'Use "an" instead of "$attemptWord" before vowel-sound word "$nextWord".'
            : 'Use "$expectedWord" instead of "$attemptWord" here.',
        explanationUr: expectedWord == 'an' && nextWord.isNotEmpty
            ? 'حرفِ علت سے شروع ہونے والے لفظ "$nextWord" سے پہلے "$attemptWord" کے بجائے "an" لگائیں۔'
            : 'یہاں "$attemptWord" کے بجائے "$expectedWord" استعمال کریں۔',
      );
    }

    if (_isCopulaOrVerbVariant(expectedWord, attemptWord)) {
      final subject = expectedIndex > 0
          ? expectedTokens[expectedIndex - 1]
          : '';
      final subjectHint = subject.isNotEmpty ? ' with "$subject"' : '';
      return MistakeInsight(
        category: MistakeCategory.tenseOrCopula,
        token: '$attemptWord → $expectedWord',
        explanationEn:
            'Verb/copula mismatch: use "$expectedWord" instead of "$attemptWord"$subjectHint.',
        explanationUr: subject.isNotEmpty
            ? 'فعل یا امدادی فعل کی غلطی: "$subject" کے ساتھ "$attemptWord" نہیں بلکہ "$expectedWord" استعمال کریں۔'
            : 'فعل یا زمانے کی غلطی: "$attemptWord" کے بجائے "$expectedWord" لگائیں۔',
      );
    }

    final distance = _levenshtein(expectedWord, attemptWord);
    final maxAllowedDistance =
        expectedWord.length <= 2 && attemptWord.length <= 2 ? 1 : 2;
    if (distance > 0 && distance <= maxAllowedDistance) {
      return MistakeInsight(
        category: MistakeCategory.spelling,
        token: '$attemptWord → $expectedWord',
        explanationEn:
            'Spelling typo: "$attemptWord" is close to "$expectedWord".',
        explanationUr:
            'املا کی معمولی غلطی: "$attemptWord" کی درست املا "$expectedWord" ہے۔',
      );
    }

    return null;
  }

  static MistakeInsight _buildMissingInsight(String word) {
    if (_articles.contains(word)) {
      return MistakeInsight(
        category: MistakeCategory.articleError,
        token: word,
        explanationEn:
            'Missing article "$word". English usually requires "a", "an", or "the" before singular countable nouns.',
        explanationUr:
            'آرٹیکل "$word" غائب ہے۔ انگریزی میں واحد قابلِ شمار اسم سے پہلے عموماً "a/an/the" لگانا ضروری ہوتا ہے۔',
      );
    }
    if (_copulaAndAuxiliaries.contains(word)) {
      return MistakeInsight(
        category: MistakeCategory.tenseOrCopula,
        token: word,
        explanationEn:
            'Missing helping/linking verb "$word". Unlike Urdu, English requires an explicit linking verb (is/am/are/was/were).',
        explanationUr:
            'امدادی فعل "$word" غائب ہے۔ انگریزی جملے میں "is/am/are" یا دیگر امدادی فعل لگانا لازمی ہے۔',
      );
    }
    return MistakeInsight(
      category: MistakeCategory.missingWord,
      token: word,
      explanationEn: 'Missing word "$word" from the target sentence.',
      explanationUr: 'ہدف جملے کا لفظ "$word" آپ کے جملے میں شامل نہیں ہے۔',
    );
  }

  static MistakeInsight _buildExtraInsight(String word) {
    if (_articles.contains(word)) {
      return MistakeInsight(
        category: MistakeCategory.articleError,
        token: word,
        explanationEn: 'Extra article "$word" is not needed in this sentence.',
        explanationUr: 'اس جملے میں اضافی آرٹیکل "$word" کی ضرورت نہیں ہے۔',
      );
    }
    return MistakeInsight(
      category: MistakeCategory.extraWord,
      token: word,
      explanationEn: 'Extra word "$word" can be removed here.',
      explanationUr: 'اضافی لفظ "$word" کو اس جملے سے ہٹایا جا سکتا ہے۔',
    );
  }

  static bool _isCopulaOrVerbVariant(String expectedWord, String attemptWord) {
    if (_copulaAndAuxiliaries.contains(expectedWord) &&
        _copulaAndAuxiliaries.contains(attemptWord)) {
      return true;
    }
    final expectedBase = _verbLemma(expectedWord);
    final attemptBase = _verbLemma(attemptWord);
    return expectedBase.length >= 2 && expectedBase == attemptBase;
  }

  static bool _isLikelyVerb(String word) {
    if (_copulaAndAuxiliaries.contains(word) ||
        _irregularBaseMap.containsKey(word)) {
      return true;
    }
    const commonVerbs = <String>{
      'eat',
      'drink',
      'go',
      'come',
      'read',
      'write',
      'speak',
      'play',
      'work',
      'study',
      'like',
      'want',
      'need',
      'know',
      'see',
      'take',
      'give',
      'make',
      'walk',
      'run',
      'live',
      'love',
      'help',
      'cook',
      'buy',
    };
    return commonVerbs.contains(word) ||
        word.endsWith('ing') ||
        word.endsWith('ed');
  }

  static String _verbLemma(String word) {
    final irregular = _irregularBaseMap[word];
    if (irregular != null) {
      return irregular;
    }
    if (word.endsWith('ies') && word.length > 4) {
      return '${word.substring(0, word.length - 3)}y';
    }
    if (word.endsWith('ied') && word.length > 4) {
      return '${word.substring(0, word.length - 3)}y';
    }
    if (word.endsWith('ing') && word.length > 5) {
      return word.substring(0, word.length - 3);
    }
    if (word.endsWith('ed') && word.length > 4) {
      return word.substring(0, word.length - 2);
    }
    if (word.endsWith('es') && word.length > 4) {
      return word.substring(0, word.length - 2);
    }
    if (word.endsWith('s') && word.length > 3 && !word.endsWith('ss')) {
      return word.substring(0, word.length - 1);
    }
    return word;
  }

  static List<String> _tokenize(String input) {
    return _tokenPattern
        .allMatches(input)
        .map((match) => match.group(0)!.toLowerCase())
        .toList(growable: false);
  }

  static bool _listsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  static List<_DiffSegment> _alignTokens(
    List<String> expected,
    List<String> attempt,
  ) {
    final m = expected.length;
    final n = attempt.length;
    final dp = List<List<int>>.generate(
      m + 1,
      (_) => List<int>.filled(n + 1, 0),
    );

    for (var i = m - 1; i >= 0; i--) {
      for (var j = n - 1; j >= 0; j--) {
        if (expected[i] == attempt[j]) {
          dp[i][j] = 1 + dp[i + 1][j + 1];
        } else {
          dp[i][j] = math.max(dp[i + 1][j], dp[i][j + 1]);
        }
      }
    }

    final matches = <(int, int)>[];
    var i = 0;
    var j = 0;
    while (i < m && j < n) {
      if (expected[i] == attempt[j]) {
        matches.add((i, j));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }

    final segments = <_DiffSegment>[];
    var expCursor = 0;
    var attCursor = 0;

    for (final (matchExp, matchAtt) in matches) {
      if (expCursor < matchExp || attCursor < matchAtt) {
        segments.add(
          _DiffSegment(
            isMatch: false,
            expectedStart: expCursor,
            expectedSlice: expected.sublist(expCursor, matchExp),
            attemptStart: attCursor,
            attemptSlice: attempt.sublist(attCursor, matchAtt),
          ),
        );
      }
      segments.add(
        _DiffSegment(
          isMatch: true,
          expectedStart: matchExp,
          expectedSlice: <String>[expected[matchExp]],
          attemptStart: matchAtt,
          attemptSlice: <String>[attempt[matchAtt]],
        ),
      );
      expCursor = matchExp + 1;
      attCursor = matchAtt + 1;
    }

    if (expCursor < m || attCursor < n) {
      segments.add(
        _DiffSegment(
          isMatch: false,
          expectedStart: expCursor,
          expectedSlice: expected.sublist(expCursor, m),
          attemptStart: attCursor,
          attemptSlice: attempt.sublist(attCursor, n),
        ),
      );
    }

    return segments;
  }

  static int _levenshtein(String a, String b) {
    if (a == b) {
      return 0;
    }
    if (a.isEmpty) {
      return b.length;
    }
    if (b.isEmpty) {
      return a.length;
    }

    var previous = List<int>.generate(b.length + 1, (index) => index);
    var current = List<int>.filled(b.length + 1, 0);

    for (var i = 1; i <= a.length; i++) {
      current[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        current[j] = math.min(
          math.min(current[j - 1] + 1, previous[j] + 1),
          previous[j - 1] + cost,
        );
      }
      final temp = previous;
      previous = current;
      current = temp;
    }

    return previous[b.length];
  }

  static String _buildSummaryEn(
    List<MistakeInsight> insights, {
    required String nativeLang,
  }) {
    if (insights.isEmpty) {
      return 'Close! Double-check punctuation and capitalization.';
    }
    final count = insights.length;
    final noun = count == 1 ? 'point' : 'points';
    final langNote = nativeLang == 'ur' ? ' (with Urdu coaching)' : '';
    return 'Found $count $noun to polish$langNote: '
        '${insights.map((e) => e.explanationEn).join(' ')}';
  }

  static String _buildSummaryUr(List<MistakeInsight> insights) {
    if (insights.isEmpty) {
      return 'بہت قریب! اوقاف اور بڑے حروف پر توجہ دیں۔';
    }
    return 'بہتری کے لیے ${insights.length} نکات ملے: '
        '${insights.map((e) => e.explanationUr).join(' ')}';
  }
}

class _IndexedToken {
  const _IndexedToken({required this.index, required this.token});

  final int index;
  final String token;
}

class _PoolEntry {
  const _PoolEntry({required this.poolIndex, required this.token});

  final int poolIndex;
  final _IndexedToken token;
}

class _DiffSegment {
  const _DiffSegment({
    required this.isMatch,
    required this.expectedStart,
    required this.expectedSlice,
    required this.attemptStart,
    required this.attemptSlice,
  });

  final bool isMatch;
  final int expectedStart;
  final List<String> expectedSlice;
  final int attemptStart;
  final List<String> attemptSlice;
}
