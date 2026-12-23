import 'dart:typed_data';

import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../domain/entities/document_entity.dart';
import '../../domain/repositories/documents_repository_contract.dart';
import '../models/document_model.dart';

class DocumentOfflineQueuedException implements Exception {
  final String message;
  const DocumentOfflineQueuedException([
    this.message =
        'Koneksi terputus. Dokumen disimpan di perangkat & akan otomatis diunggah saat online.',
  ]);
  @override
  String toString() => message;
}

class DocumentsRepository implements DocumentsRepositoryContract {
  @override
  Future<({List<DocumentEntity> documents, bool fromCache})> fetchDocuments({
    required String tab,
    required String category,
    required String search,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final cacheKey = 'documents.list.$tab';
    try {
      final response = await services.apiClient.get(
        '/documents',
        query: {
          'tab': tab,
          if (category != 'semua') 'category': category,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'per_page': 40,
        },
      );
      if (category == 'semua' && search.trim().isEmpty) {
        // Cache is best effort; an unavailable local key must not hide fresh API data.
        try {
          await services.db.writeCache(cacheKey, response.dataList);
        } catch (_) {}
      }
      final serverDocs = response.dataList
          .whereType<Map>()
          .map(
            (item) => DocumentModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
      final pending = tab == 'active'
          ? await _pendingOutboxDocs()
          : const <DocumentEntity>[];
      return (documents: [...pending, ...serverDocs], fromCache: false);
    } on ApiException catch (error) {
      if (!error.isRetryable) rethrow;
      final cached = await services.db.readCacheList(cacheKey);
      if (cached == null) {
        final pending = tab == 'active'
            ? await _pendingOutboxDocs()
            : const <DocumentEntity>[];
        if (pending.isNotEmpty) {
          return (documents: pending, fromCache: true);
        }
        rethrow;
      }
      final docs = cached
          .whereType<Map>()
          .map(
            (item) => DocumentModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
      final pending = tab == 'active'
          ? await _pendingOutboxDocs()
          : const <DocumentEntity>[];
      return (documents: [...pending, ...docs], fromCache: true);
    }
  }

  Future<List<DocumentEntity>> _pendingOutboxDocs() async {
    try {
      final rows = await AppServices.instance.db.pendingOutbox();
      final pending = <DocumentEntity>[];
      for (final row in rows) {
        if (row.kind != 'document' ||
            row.method != 'POST' ||
            row.path != '/documents') {
          continue;
        }
        final decoded = await AppServices.instance.outbox.decodePayload(row.payloadJson);
        final fields = decoded;
        pending.add(
          DocumentEntity(
            id: -row.id,
            name: fields['name']?.toString() ?? row.label,
            category: fields['category']?.toString() ?? 'lainnya',
            projectName: 'Menunggu Sinkronisasi',
            projectId: int.tryParse('${fields['project_id'] ?? ''}'),
            size: 'Antrean Offline',
            uploadedBy: 'Anda (Offline)',
            isArchived: false,
            createdAt: row.createdAt,
            externalUrl: fields['external_url']?.toString(),
            hasSystemFile: false,
            isPendingSync: true,
          ),
        );
      }
      return pending;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String> toggleArchive(DocumentEntity document) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final action = document.isArchived ? 'restore' : 'archive';
    final online = await services.connectivity.checkOnline();
    if (!online) {
      await services.outbox.enqueueOnly(
        kind: 'document',
        label:
            '${document.isArchived ? 'Pulihkan' : 'Arsipkan'}: ${document.name}',
        method: 'PATCH',
        path: '/documents/${document.id}/$action',
      );
      return 'Offline: aksi arsip disimpan & akan otomatis sinkron saat terhubung.';
    }
    try {
      final response = await services.apiClient.patch(
        '/documents/${document.id}/$action',
      );
      return response.message;
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
      await services.outbox.enqueueOnly(
        kind: 'document',
        label:
            '${document.isArchived ? 'Pulihkan' : 'Arsipkan'}: ${document.name}',
        method: 'PATCH',
        path: '/documents/${document.id}/$action',
      );
      return 'Koneksi terganggu: aksi arsip masuk antrean & akan sinkron otomatis.';
    }
  }

  @override
  Future<String> deleteDocument(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'document.delete',
      entityType: 'document',
      operation: 'delete',
      serverEntityId: '$id',
      label: 'Hapus dokumen proyek',
      method: 'DELETE',
      path: '/documents/$id',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<void> uploadDocument({
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
    void Function(int sent, int total)? onProgress,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final hasFile = path != null || bytes != null;
    final files = hasFile
        ? [
            ApiFile(
              field: 'document_file',
              path: path ?? '',
              filename: filename,
              bytes: bytes,
            ),
          ]
        : const <ApiFile>[];

    final online = await services.connectivity.checkOnline();
    if (!online) {
      await services.outbox.enqueueOnly(
        kind: 'document',
        label: 'Unggah Dokumen: ${fields['name'] ?? 'Dokumen'}',
        method: 'POST',
        path: '/documents',
        payload: fields,
        files: files,
      );
      throw const DocumentOfflineQueuedException();
    }

    try {
      await services.apiClient.request(
        'POST',
        '/documents',
        body: fields,
        files: files,
        onProgress: onProgress,
      );
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
      await services.outbox.enqueueOnly(
        kind: 'document',
        label: 'Unggah Dokumen: ${fields['name'] ?? 'Dokumen'}',
        method: 'POST',
        path: '/documents',
        payload: fields,
        files: files,
      );
      throw const DocumentOfflineQueuedException();
    }
  }

  @override
  Future<void> updateDocument(
    int id, {
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
    void Function(int sent, int total)? onProgress,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final hasFile = path != null || bytes != null;
    final files = hasFile
        ? [
            ApiFile(
              field: 'document_file',
              path: path ?? '',
              filename: filename,
              bytes: bytes,
            ),
          ]
        : const <ApiFile>[];

    try {
      await services.apiClient.request(
        'POST',
        '/documents/$id',
        body: fields,
        files: files,
        onProgress: onProgress,
      );
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
      await services.outbox.enqueueOnly(
        kind: 'document.update',
        entityType: 'document',
        operation: 'update',
        serverEntityId: '$id',
        label: 'Perbarui dokumen proyek',
        method: 'POST',
        path: '/documents/$id',
        payload: fields,
        files: files,
      );
      throw const DocumentOfflineQueuedException(
        'Koneksi terganggu. Perubahan dokumen disimpan di perangkat dan akan otomatis diunggah saat online.',
      );
    }
  }
}
