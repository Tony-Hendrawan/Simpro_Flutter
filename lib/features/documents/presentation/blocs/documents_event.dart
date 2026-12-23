part of 'documents_bloc.dart';

abstract class DocumentsEvent extends Equatable {
  const DocumentsEvent();

  @override
  List<Object?> get props => [];
}

class DocumentsLoadRequested extends DocumentsEvent {
  final String tab;
  final String category;
  final String search;
  final Completer<void>? completer;

  const DocumentsLoadRequested({
    required this.tab,
    required this.category,
    required this.search,
    this.completer,
  });

  @override
  List<Object?> get props => [tab, category, search];
}

class DocumentsToggleArchiveRequested extends DocumentsEvent {
  final DocumentEntity document;
  final Completer<String>? completer;

  const DocumentsToggleArchiveRequested(this.document, {this.completer});

  @override
  List<Object?> get props => [document.id];
}

class DocumentsDeleteRequested extends DocumentsEvent {
  final int id;
  final Completer<String>? completer;

  const DocumentsDeleteRequested(this.id, {this.completer});

  @override
  List<Object?> get props => [id];
}
