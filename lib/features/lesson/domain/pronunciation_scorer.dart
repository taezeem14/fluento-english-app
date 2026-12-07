import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Word-level alignment result between an expected token and recognized speech.
final class TokenMatch extends Equatable {
  const TokenMatch({
    required this.expected,
    required this.spoken,
    required this.matched,
  });

  final String expected;
  final String? spoken;
  final bool matched;

  @override
  List<Object?> get props => [expected, spoken, matched];

  @override
  bool get stringify => true;
}

/// Overall pronunciation evaluation output.
final class PronunciationResult extends Equatable {
  const PronunciationResult({
    required this.score,
    required this.passed,
    required this.levenshteinSimilarity,
    required this.tokenSimilarity,
    required this.tokens,
  });

  final double score;
  final bool passed;
  final double levenshteinSimilarity;
  final double tokenSimilarity;
  final List<TokenMatch> tokens;

  @override
  List<Object?> get props => [
    score,
    passed,
    levenshteinSimilarity,
    tokenSimilarity,
    tokens,
  ];

  @override
  bool get stringify => true;
}

/// Pure Dart offline pronunciation scorer combining normalized Levenshtein
/// similarity and LCS token alignment.
final class PronunciationScorer {
  const PronunciationScorer();

  static const double defaultPassThreshold = 0.72;

  static const Map<String, String> _contractions = {
    "i'm": 'i am',
    "you're": 'you are',
    "we're": 'we are',
    "they're": 'they are',
    "he's": 'he is',
    "she's": 'she is',
    "it's": 'it is',
    "that's": 'that is',
    "what's": 'what is',
    "who's": 'who is',
    "where's": 'where is',
    "there's": 'there is',
    "here's": 'here is',
    "let's": 'let us',
    "can't": 'cannot',
    "won't": 'will not',
    "don't": 'do not',
    "doesn't": 'does not',
    "didn't": 'did not',
    "isn't": 'is not',
    "aren't": 'are not',
    "wasn't": 'was not',
    "weren't": 'were not',
    "haven't": 'have not',
    "hasn't": 'has not',
    "hadn't": 'had not',
    "wouldn't": 'would not',
    "couldn't": 'could not',
    "shouldn't": 'should not',
    "mustn't": 'must not',
    "i've": 'i have',
    "you've": 'you have',
    "we've": 'we have',
    "they've": 'they have',
    "i'll": 'i will',
    "you'll": 'you will',
    "he'll": 'he will',
    "she'll": 'she will',
    "we'll": 'we will',
    "they'll": 'they will',
    "it'll": 'it will',
    "i'd": 'i would',
    "you'd": 'you would',
    "he'd": 'he would',
    "she'd": 'she would',
    "we'd": 'we would',
    "they'd": 'they would',
  };

  static final RegExp _apostropheRegex = RegExp('[\u2018\u2019\u02BC`]');
  static final RegExp _nonWordRegex = RegExp(r"[^a-z0-9'\s]");
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  /// Scores [recognized] speech transcript against [expected] prompt text.
  static PronunciationResult score({
    required String expected,
    required String recognized,
    double passThreshold = defaultPassThreshold,
  }) {
    final normExpected = normalize(expected);
    final normRecognized = normalize(recognized);

    if (normExpected.isEmpty) {
      return const PronunciationResult(
        score: 0,
        passed: false,
        levenshteinSimilarity: 0,
        tokenSimilarity: 0,
        tokens: [],
      );
    }

    final expectedTokens = normExpected.split(' ');
    final recognizedTokens = normRecognized.isEmpty
        ? const <String>[]
        : normRecognized.split(' ');

    final levSimilarity = _levenshteinSimilarity(normExpected, normRecognized);
    final tokenMatches = _alignTokens(expectedTokens, recognizedTokens);

    final matchedCount = tokenMatches.where((t) => t.matched).length;
    final denominator = math.max(
      expectedTokens.length,
      recognizedTokens.length,
    );
    final tokenSim = denominator == 0 ? 0.0 : matchedCount / denominator;

    final combined = (0.5 * levSimilarity + 0.5 * tokenSim)
        .clamp(0, 1)
        .toDouble();

    return PronunciationResult(
      score: combined,
      passed: combined >= passThreshold,
      levenshteinSimilarity: levSimilarity,
      tokenSimilarity: tokenSim,
      tokens: tokenMatches,
    );
  }

  /// Normalizes case, smart apostrophes, common English contractions, and
  /// punctuation.
  static String normalize(String input) {
    final lower = input.toLowerCase().replaceAll(_apostropheRegex, "'");
    final cleaned = lower.replaceAll(_nonWordRegex, ' ');
    final rawTokens = cleaned
        .trim()
        .split(_multiSpaceRegex)
        .where((token) => token.isNotEmpty);

    final expanded = <String>[];
    for (final raw in rawTokens) {
      final trimmedQuotes = raw.replaceAll(RegExp(r"^'+|'+$"), '');
      if (trimmedQuotes.isEmpty) {
        continue;
      }
      final expansion = _contractions[trimmedQuotes];
      if (expansion != null) {
        expanded.addAll(expansion.split(' '));
      } else {
        expanded.add(trimmedQuotes.replaceAll("'", ''));
      }
    }

    return expanded.join(' ');
  }

  static double _levenshteinSimilarity(String a, String b) {
    final maxLen = math.max(a.length, b.length);
    if (maxLen == 0) {
      return 1;
    }
    if (a.isEmpty || b.isEmpty) {
      return 0;
    }
    final dist = _levenshteinDistance(a, b);
    return (1 - (dist / maxLen)).clamp(0, 1).toDouble();
  }

  static int _levenshteinDistance(String a, String b) {
    final m = a.length;
    final n = b.length;
    var previous = List<int>.generate(n + 1, (j) => j);
    var current = List<int>.filled(n + 1, 0);

    for (var i = 1; i <= m; i++) {
      current[0] = i;
      final aUnit = a.codeUnitAt(i - 1);
      for (var j = 1; j <= n; j++) {
        final cost = aUnit == b.codeUnitAt(j - 1) ? 0 : 1;
        final deletion = previous[j] + 1;
        final insertion = current[j - 1] + 1;
        final substitution = previous[j - 1] + cost;
        current[j] = math.min(math.min(deletion, insertion), substitution);
      }
      final swap = previous;
      previous = current;
      current = swap;
    }

    return previous[n];
  }

  /// Aligns [expectedTokens] against [recognizedTokens] using Longest Common
  /// Subsequence so skipped or inserted words do not desynchronize the rest of
  /// the utterance.
  static List<TokenMatch> _alignTokens(
    List<String> expectedTokens,
    List<String> recognizedTokens,
  ) {
    final m = expectedTokens.length;
    final n = recognizedTokens.length;

    // Build LCS DP table.
    final dp = List<List<int>>.generate(
      m + 1,
      (_) => List<int>.filled(n + 1, 0),
    );
    for (var i = m - 1; i >= 0; i--) {
      for (var j = n - 1; j >= 0; j--) {
        if (expectedTokens[i] == recognizedTokens[j]) {
          dp[i][j] = 1 + dp[i + 1][j + 1];
        } else {
          dp[i][j] = math.max(dp[i + 1][j], dp[i][j + 1]);
        }
      }
    }

    // Backtrack to locate exact matched expected -> recognized indices.
    final matchedRecIndexForExp = List<int?>.filled(m, null);
    final usedRecIndices = <int>{};
    var i = 0;
    var j = 0;
    while (i < m && j < n) {
      if (expectedTokens[i] == recognizedTokens[j]) {
        matchedRecIndexForExp[i] = j;
        usedRecIndices.add(j);
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }

    // Pair unmatched expected words with nearby unused spoken words if any.
    var nextUnusedRec = 0;
    final matches = <TokenMatch>[];
    for (var idx = 0; idx < m; idx++) {
      final matchedRec = matchedRecIndexForExp[idx];
      if (matchedRec != null) {
        matches.add(
          TokenMatch(
            expected: expectedTokens[idx],
            spoken: recognizedTokens[matchedRec],
            matched: true,
          ),
        );
        nextUnusedRec = math.max(nextUnusedRec, matchedRec + 1);
      } else {
        String? candidateSpoken;
        while (nextUnusedRec < n && usedRecIndices.contains(nextUnusedRec)) {
          nextUnusedRec++;
        }
        // Only associate an unused spoken token if it falls before the next
        // matched expected word's anchor.
        int? nextAnchorRec;
        for (var k = idx + 1; k < m; k++) {
          if (matchedRecIndexForExp[k] != null) {
            nextAnchorRec = matchedRecIndexForExp[k];
            break;
          }
        }
        if (nextUnusedRec < n &&
            (nextAnchorRec == null || nextUnusedRec < nextAnchorRec)) {
          candidateSpoken = recognizedTokens[nextUnusedRec];
          usedRecIndices.add(nextUnusedRec);
          nextUnusedRec++;
        }
        matches.add(
          TokenMatch(
            expected: expectedTokens[idx],
            spoken: candidateSpoken,
            matched: false,
          ),
        );
      }
    }

    return matches;
  }
}
