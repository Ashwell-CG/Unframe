import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Project index plus the document JSON. Media bytes are not stored here.
class Projects extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  IntColumn get modifiedAtMs => integer()();
  IntColumn get slideCount => integer()();
  TextColumn get body => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Projects])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'unframe'));

  @override
  int get schemaVersion => 1;
}
