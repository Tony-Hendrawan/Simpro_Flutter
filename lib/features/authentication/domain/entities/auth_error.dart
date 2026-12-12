import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../../core/network/api_exception.dart';

enum AuthErrorKind {
  validation,
  invalidCredentials,
  forbidden,
  rateLimited,
  networkTimeout,
  networkOffline,
  serverError,
  endpointNotFound,
  invalidResponse,
  unknown,
}

/// Representasi error login terstruktur untuk pop-up & handler error spesifik.
class AuthError extends Equatable {
  final AuthErrorKind kind;
  final String title;
  final String message;
  final String hint;
  final int? statusCode;

  const AuthError({
    required this.kind,
    required this.title,
    required this.message,
    required this.hint,
    this.statusCode,
  });

  bool get canAdjustServer =>
      kind == AuthErrorKind.networkOffline ||
      kind == AuthErrorKind.networkTimeout ||
      kind == AuthErrorKind.endpointNotFound ||
      kind == AuthErrorKind.invalidResponse;

  String get badgeLabel {
    return switch (kind) {
      AuthErrorKind.validation => statusCode != null ? 'VALIDASI $statusCode' : 'VALIDASI',
      AuthErrorKind.invalidCredentials => 'OTENTIKASI 401',
      AuthErrorKind.forbidden => 'AKSES DITOLAK 403',
      AuthErrorKind.rateLimited => 'BATAS PERCOBAAN 429',
      AuthErrorKind.networkTimeout => 'WAKTU HABIS',
      AuthErrorKind.networkOffline => 'KONEKSI GAGAL',
      AuthErrorKind.serverError => statusCode != null ? 'SERVER $statusCode' : 'SERVER ERROR',
      AuthErrorKind.endpointNotFound => 'ENDPOINT 404',
      AuthErrorKind.invalidResponse => 'RESPONS TIDAK VALID',
      AuthErrorKind.unknown => 'KESALAHAN SISTEM',
    };
  }

  factory AuthError.validation(String message, {int? statusCode}) {
    return AuthError(
      kind: AuthErrorKind.validation,
      title: 'Data Login Belum Valid',
      message: message,
      hint: 'Pastikan username dan kata sandi terisi lengkap dengan format yang benar.',
      statusCode: statusCode,
    );
  }

  factory AuthError.fromException(Object error) {
    if (error is AuthError) return error;

    if (error is ApiException) {
      final code = error.statusCode;

      if (error.isNetwork) {
        final lower = error.message.toLowerCase();
        final isTimeout = lower.contains('timeout') || lower.contains('lambat') || lower.contains('merespons');
        if (isTimeout) {
          return AuthError(
            kind: AuthErrorKind.networkTimeout,
            title: 'Koneksi Terlalu Lama',
            message: 'Sistem belum menerima jawaban dari layanan login.',
            hint: 'Periksa koneksi internet Anda dan coba lagi beberapa saat kemudian.',
          );
        }
        return AuthError(
          kind: AuthErrorKind.networkOffline,
          title: 'Koneksi Belum Tersedia',
          message: 'Layanan login belum dapat dihubungi.',
          hint: 'Periksa koneksi internet atau jaringan lokal Anda, lalu coba lagi.',
        );
      }

      if (code == 401) {
        return AuthError(
          kind: AuthErrorKind.invalidCredentials,
          title: 'Data Login Tidak Sesuai',
          message: 'Username atau kata sandi yang Anda masukkan tidak sesuai.',
          hint: 'Periksa kembali data login Anda lalu coba lagi.',
          statusCode: code,
        );
      }

      if (code == 403) {
        return AuthError(
          kind: AuthErrorKind.forbidden,
          title: 'Akses Tidak Diizinkan',
          message: 'Akun ini belum memiliki izin untuk masuk ke aplikasi.',
          hint: 'Hubungi Administrator atau Owner untuk memeriksa hak akses akun.',
          statusCode: code,
        );
      }

      if (code == 404) {
        return AuthError(
          kind: AuthErrorKind.endpointNotFound,
          title: 'Layanan Login Tidak Tersedia',
          message: 'Alamat layanan login belum tersedia.',
          hint: 'Periksa konfigurasi alamat API atau hubungi administrator.',
          statusCode: code,
        );
      }

      if (code == 422) {
        return AuthError.validation(error.message, statusCode: code);
      }

      if (code == 429) {
        return const AuthError(
          kind: AuthErrorKind.rateLimited,
          title: 'Terlalu Banyak Percobaan',
          message: 'Jumlah percobaan login telah melewati batas sementara.',
          hint: 'Tunggu sampai waktu yang ditampilkan berakhir sebelum mencoba lagi.',
          statusCode: 429,
        );
      }

      if (code != null && code >= 500) {
        if (code == 502 && error.message.toLowerCase().contains('token')) {
          return AuthError(
            kind: AuthErrorKind.invalidResponse,
            title: 'Respons Layanan Tidak Valid',
            message: 'Layanan login mengirimkan jawaban yang tidak dapat diproses.',
            hint: 'Coba lagi beberapa saat kemudian atau hubungi administrator.',
            statusCode: code,
          );
        }
        return AuthError(
          kind: AuthErrorKind.serverError,
          title: 'Layanan Sedang Mengalami Gangguan',
          message: 'Layanan login sedang mengalami gangguan sementara.',
          hint: 'Coba lagi beberapa saat kemudian. Jika masalah berlanjut, hubungi administrator.',
          statusCode: code,
        );
      }

      return AuthError(
        kind: AuthErrorKind.unknown,
        title: 'Login Belum Berhasil',
        message: 'Sistem belum dapat menyelesaikan proses login.',
        hint: 'Coba lagi beberapa saat kemudian.',
        statusCode: code,
      );
    }

    if (error is TimeoutException) {
      return const AuthError(
        kind: AuthErrorKind.networkTimeout,
        title: 'Waktu Koneksi Habis',
        message: 'Permintaan login melewati batas waktu tunggu.',
        hint: 'Periksa kestabilan jaringan dan status server SIMPRO.',
      );
    }

    if (error is FormatException) {
      return const AuthError(
        kind: AuthErrorKind.invalidResponse,
        title: 'Respons Layanan Tidak Valid',
        message: 'Jawaban dari layanan login tidak dapat diproses.',
        hint: 'Coba lagi beberapa saat kemudian atau hubungi administrator.',
      );
    }

    return AuthError(
      kind: AuthErrorKind.unknown,
      title: 'Login Belum Berhasil',
      message: 'Sistem belum dapat menyelesaikan proses login.',
      hint: 'Silakan coba lagi beberapa saat kemudian.',
    );
  }

  @override
  String toString() => message;

  @override
  List<Object?> get props => [kind, title, message, hint, statusCode];
}
