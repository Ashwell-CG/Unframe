import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:unframe_core/unframe_core.dart';

import 'app_database.dart';

class DriftDocumentRepository implements DocumentRepository {
  DriftDocumentRepository(this._db);
  final AppDatabase _db;

  @override
  Future<List<ProjectSummary>> list() async {
    final rows = await (_db.select(
      _db.projects,
    )..orderBy([(t) => OrderingTerm.desc(t.modifiedAtMs)])).get();
    return [
      for (final r in rows)
        ProjectSummary(
          id: r.id,
          title: r.title,
          modifiedAt: DateTime.fromMillisecondsSinceEpoch(
            r.modifiedAtMs,
            isUtc: true,
          ),
          slideCount: r.slideCount,
        ),
    ];
  }

  @override
  Future<UnframeDocument?> load(String id) async {
    final row = await (_db.select(
      _db.projects,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return UnframeDocument.fromJson(
      (jsonDecode(row.body) as Map).cast<String, Object?>(),
    );
  }

  @override
  Future<void> save(UnframeDocument doc) async {
    try {
      await _db
          .into(_db.projects)
          .insertOnConflictUpdate(
            ProjectsCompanion.insert(
              id: doc.id,
              title: doc.title,
              modifiedAtMs: doc.modifiedAt.millisecondsSinceEpoch,
              slideCount: doc.canvas.slideCount,
              body: jsonEncode(doc.toJson()),
            ),
          );
    } on Object catch (e) {
      throw StorageFailure('Could not save project: $e');
    }
  }

  @override
  Future<void> delete(String id) =>
      (_db.delete(_db.projects)..where((t) => t.id.equals(id))).go();
}
