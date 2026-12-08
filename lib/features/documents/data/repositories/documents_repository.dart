import 'dart:typed_data';

import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/document_entity.dart';
import '../../domain/repositories/documents_repository_contract.dart';
import '../models/document_model.dart';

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
        await services.db.writeCache(cacheKey, response.dataList);
      }
      return (
        documents: response.dataList
            .whereType<Map>()
            .map(
              (item) => DocumentModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(),
        fromCache: false,
      );
    } on ApiException catch (error) {
      if (!error.isRetryable) rethrow;
      final cached = await services.db.readCacheList(cacheKey);
      if (cached == null) rethrow;
      final docs = cached
          .whereType<Map>()
          .map(
            (item) => DocumentModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
      return (documents: docs, fromCache: true);
    }
  }

  @override
  Future<String> toggleArchive(DocumentEntity document) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final action = document.isArchived ? 'restore' : 'archive';
    final response = await AppServices.instance.apiClient.patch(
      '/documents/${document.id}/$action',
    );
    return response.message;
  }

  @override
  Future<String> deleteDocument(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final response = await AppServices.instance.apiClient.delete(
      '/documents/$id',
    );
    return response.message;
  }

  @override
  Future<void> uploadDocument({
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final hasFile = path != null || bytes != null;
    await AppServices.instance.apiClient.request(
      'POST',
      '/documents',
      body: fields,
      files: hasFile
          ? [
              ApiFile(
                field: 'document_file',
                path: path ?? '',
                filename: filename,
                bytes: bytes,
              ),
            ]
          : const [],
    );
  }
}
