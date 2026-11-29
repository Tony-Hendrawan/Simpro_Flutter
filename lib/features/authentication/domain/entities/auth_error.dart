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
            title: 'Waktu Koneksi Habis',
            message: error.message,
            hint: 'Server membutuhkan waktu terlalu lama. Pastikan backend Laravel berjalan normal.',
          );
        }
        return AuthError(
          kind: AuthErrorKind.networkOffline,
          title: 'Tidak Dapat Terhubung ke Server',
          message: error.message,
          hint: 'Periksa koneksi internet/Wi-Fi Anda atau pastikan server API tujuan sedang aktif.',
        );
      }

      if (code == 401) {
        return AuthError(
          kind: AuthErrorKind.invalidCredentials,
          title: 'Username atau Kata Sandi Salah',
          message: error.message,
          hint: 'Periksa kembali penulisan username (huruf kecil/besar) dan kata sandi Anda.',
          statusCode: code,
        );
      }

      if (code == 403) {
        return AuthError(
          kind: AuthErrorKind.forbidden,
          title: 'Akses Ditolak',
          message: error.message,
          hint: 'Akun Anda tidak memiliki izin akses. Hubungi Administrator atau Owner.',
          statusCode: code,
        );
      }

      if (code == 404) {
        return AuthError(
          kind: AuthErrorKind.endpointNotFound,
          title: 'Endpoint API Tidak Ditemukan',
          message: error.message,
          hint: 'Pastikan Base URL server mengarah ke backend SIMPRO yang benar (/api/v1).',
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
          message: 'Anda terlalu sering mencoba masuk dalam waktu singkat.',
          hint: 'Demi keamanan akun, tunggu sekitar 1 menit sebelum mencoba masuk kembali.',
          statusCode: 429,
        );
      }

      if (code != null && code >= 500) {
        if (code == 502 && error.message.toLowerCase().contains('token')) {
          return AuthError(
            kind: AuthErrorKind.invalidResponse,
            title: 'Respons Server Tidak Valid',
            message: error.message,
            hint: 'Periksa kembali alamat API server di pengaturan jika masalah berlanjut.',
            statusCode: code,
          );
        }
        return AuthError(
          kind: AuthErrorKind.serverError,
          title: 'Gangguan pada Server',
          message: error.message,
          hint: 'Server backend mengalami kendala sementara (HTTP $code). Coba beberapa saat lagi.',
          statusCode: code,
        );
      }

      return AuthError(
        kind: AuthErrorKind.unknown,
        title: 'Gagal Masuk ke Sistem',
        message: error.message,
        hint: 'Coba ulangi kembali atau periksa konfigurasi koneksi server.',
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
        title: 'Format Respons Tidak Dikenali',
        message: 'Server mengirimkan data yang tidak sesuai format JSON SIMPRO.',
        hint: 'Pastikan URL server mengarah ke layanan API SIMPRO yang benar.',
      );
    }

    return AuthError(
      kind: AuthErrorKind.unknown,
      title: 'Gagal Masuk ke Sistem',
      message: 'Terjadi kesalahan tidak terduga: $error',
      hint: 'Silakan tutup pesan ini dan coba masuk kembali.',
    );
  }

  @override
  String toString() => message;

  @override
  List<Object?> get props => [kind, title, message, hint, statusCode];
}
