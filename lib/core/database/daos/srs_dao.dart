import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/tables.dart';

part 'srs_dao.g.dart';

/// Data access object for spaced-repetition (SM-2) review cards.
@DriftAccessor(tables: [SrsCards])
class SrsDao extends DatabaseAccessor<AppDatabase> with _$SrsDaoMixin {
  SrsDao(super.attachedDatabase);

  /// Streams all SRS cards for [profileId], ordered by earliest due date.
  Stream<List<SrsCard>> watchCardsForProfile(String profileId) {
    return (select(srsCards)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.asc(t.dueAt)]))
        .watch();
  }

  /// Fetches all SRS cards for [profileId], ordered by earliest due date.
  Future<List<SrsCard>> getCardsForProfile(String profileId) {
    return (select(srsCards)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.asc(t.dueAt)]))
        .get();
  }

  /// Fetches a single SRS card by composite key.
  Future<SrsCard?> getCard(String profileId, String itemType, String itemId) {
    return (select(srsCards)..where(
          (t) =>
              t.profileId.equals(profileId) &
              t.itemType.equals(itemType) &
              t.itemId.equals(itemId),
        ))
        .getSingleOrNull();
  }

  /// Inserts or updates an SRS card.
  Future<void> upsertCard(SrsCardsCompanion card) {
    return into(srsCards).insertOnConflictUpdate(card);
  }

  /// Streams SRS cards for [profileId] due on or before [asOf].
  Stream<List<SrsCard>> watchDueCards(
    String profileId,
    DateTime asOf, {
    int? limit,
  }) {
    final stmt = select(srsCards)
      ..where(
        (t) =>
            t.profileId.equals(profileId) & t.dueAt.isSmallerOrEqualValue(asOf),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.dueAt)]);
    if (limit != null) {
      stmt.limit(limit);
    }
    return stmt.watch();
  }

  /// Fetches SRS cards for [profileId] due on or before [asOf].
  Future<List<SrsCard>> getDueCards(
    String profileId,
    DateTime asOf, {
    int? limit,
  }) {
    final stmt = select(srsCards)
      ..where(
        (t) =>
            t.profileId.equals(profileId) & t.dueAt.isSmallerOrEqualValue(asOf),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.dueAt)]);
    if (limit != null) {
      stmt.limit(limit);
    }
    return stmt.get();
  }

  /// Streams the count of cards due on or before [asOf] for [profileId].
  Stream<int> watchDueCount(String profileId, DateTime asOf) {
    final countExp = srsCards.itemId.count();
    final query = selectOnly(srsCards)
      ..addColumns([countExp])
      ..where(
        srsCards.profileId.equals(profileId) &
            srsCards.dueAt.isSmallerOrEqualValue(asOf),
      );
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  /// Fetches cards due within `[start, end]` for review forecast charts.
  Future<List<SrsCard>> getCardsDueBetween(
    String profileId,
    DateTime start,
    DateTime end,
  ) {
    return (select(srsCards)
          ..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.dueAt.isBiggerOrEqualValue(start) &
                t.dueAt.isSmallerOrEqualValue(end),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.dueAt)]))
        .get();
  }

  /// Deletes a single SRS card by composite key.
  Future<int> deleteCard(String profileId, String itemType, String itemId) {
    return (delete(srsCards)..where(
          (t) =>
              t.profileId.equals(profileId) &
              t.itemType.equals(itemType) &
              t.itemId.equals(itemId),
        ))
        .go();
  }
}
