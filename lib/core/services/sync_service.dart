import 'dart:convert';
import 'dart:math';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../database/local_database.dart';
import 'supabase_service.dart';

enum SyncStateStatus { idle, syncing, offline, synced, conflict, error }

class SyncSummary {
  final SyncStateStatus status;
  final int pendingOps;
  final int conflictCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  const SyncSummary({
    required this.status,
    this.pendingOps = 0,
    this.conflictCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });
}

class SyncService {
  SyncService(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Future<void> enqueueOperation({
    required String userId,
    required String workspaceId,
    required String entityType,
    required String entityId,
    required String operation,
    required int baseVersion,
    required Map<String, dynamic> payload,
  }) async {
    await _db.into(_db.localSyncOutbox).insert(
          LocalSyncOutboxCompanion.insert(
            clientOpId: _uuid.v4(),
            userId: userId,
            workspaceId: workspaceId,
            entityType: entityType,
            entityId: entityId,
            operation: operation,
            baseVersion: Value(baseVersion),
            payloadJson: jsonEncode(payload),
          ),
        );
  }

  Future<SyncSummary> processOutbox(String userId) async {
    final pending = await (_db.select(_db.localSyncOutbox)
          ..where((t) =>
              t.userId.equals(userId) & t.status.isIn(['pending', 'retry'])))
        .get();

    final client = SupabaseService.clientOrNull;
    if (client == null) {
      return SyncSummary(
        status: SyncStateStatus.offline,
        pendingOps: pending.length,
      );
    }

    int conflicts = 0;
    for (final op in pending) {
      try {
        if (op.entityType == 'task') {
          final payload = jsonDecode(op.payloadJson) as Map<String, dynamic>;
          final res = await client.rpc('sync_task_upsert', params: {
            'p_client_op_id': op.clientOpId,
            'p_task_id': op.entityId,
            'p_workspace_id': op.workspaceId,
            'p_base_version': op.baseVersion,
            'p_payload': payload,
          });
          final resultMap = Map<String, dynamic>.from(res as Map);
          if (resultMap['status'] == 'conflict') {
            conflicts++;
            await (_db.update(_db.localSyncOutbox)
                  ..where((t) => t.clientOpId.equals(op.clientOpId)))
                .write(const LocalSyncOutboxCompanion(
              status: Value('conflict'),
            ));
          } else {
            await (_db.delete(_db.localSyncOutbox)
                  ..where((t) => t.clientOpId.equals(op.clientOpId)))
                .go();
          }
        }
      } catch (e) {
        final nextRetry = op.retryCount + 1;
        await (_db.update(_db.localSyncOutbox)
              ..where((t) => t.clientOpId.equals(op.clientOpId)))
            .write(LocalSyncOutboxCompanion(
          retryCount: Value(nextRetry),
          status: Value(nextRetry >= 5 ? 'failed' : 'retry'),
          lastError: Value(e.toString()),
        ));
      }
    }

    final remaining = await (_db.select(_db.localSyncOutbox)
          ..where((t) => t.userId.equals(userId)))
        .get();

    return SyncSummary(
      status: conflicts > 0 ? SyncStateStatus.conflict : SyncStateStatus.synced,
      pendingOps: remaining.length,
      conflictCount: conflicts,
      lastSyncedAt: DateTime.now().toUtc(),
    );
  }

  static Duration backoffDuration(int retryCount) {
    final seconds = min(300, pow(2, retryCount).toInt());
    return Duration(seconds: seconds);
  }
}
