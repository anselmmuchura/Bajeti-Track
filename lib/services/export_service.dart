import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/money.dart';
import '../models/category.dart';
import '../models/money_transaction.dart';
import '../models/wallet.dart';
import 'export_rows.dart';
import 'xlsx_builder.dart';

class ExportException implements Exception {
  ExportException(this.message);
  final String message;

  @override
  String toString() => message;
}

enum ExportFormat {
  csv('CSV', 'csv', 'text/csv'),
  xlsx(
    'Excel',
    'xlsx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );

  const ExportFormat(this.label, this.extension, this.mimeType);

  final String label;
  final String extension;
  final String mimeType;
}

/// What an export produced.
class ExportResult {
  const ExportResult({required this.file, required this.count});

  final File file;
  final int count;
}

/// Reads a household's transactions, turns them into a CSV or Excel file in
/// the phone's temporary folder and hands it to the share sheet (save to
/// Files / Drive, email, ...).
class ExportService {
  ExportService(this._db);

  final FirebaseFirestore _db;

  static const int _pageSize = 1000;

  /// Transactions from [start] (included) to [end] (excluded), oldest first.
  /// Either bound can be null for "no limit". Read in pages of 1000.
  Future<List<MoneyTransaction>> fetchTransactions(
    String hid, {
    DateTime? start,
    DateTime? end,
  }) async {
    Query<Map<String, dynamic>> query =
        _db.collection('households').doc(hid).collection('transactions');
    if (start != null) {
      query = query.where(
        'date',
        isGreaterThanOrEqualTo: Timestamp.fromDate(start),
      );
    }
    if (end != null) {
      query = query.where('date', isLessThan: Timestamp.fromDate(end));
    }
    query = query.orderBy('date');

    final out = <MoneyTransaction>[];
    DocumentSnapshot<Map<String, dynamic>>? last;
    while (true) {
      var page = query.limit(_pageSize);
      if (last != null) page = page.startAfterDocument(last);
      final snap = await page.get();
      out.addAll(snap.docs.map(MoneyTransaction.fromDoc));
      if (snap.docs.length < _pageSize) break;
      last = snap.docs.last;
    }
    return out;
  }

  /// Builds and writes the file. Returns null when there is nothing to export.
  Future<ExportResult?> export({
    required String hid,
    required ExportFormat format,
    required Currency currency,
    required List<Category> categories,
    required List<Wallet> wallets,
    DateTime? start,
    DateTime? end,
  }) async {
    final transactions = await fetchTransactions(hid, start: start, end: end);
    if (transactions.isEmpty) return null;

    final rows = buildTxRows(transactions, currency, categories, wallets);

    final List<int> bytes;
    switch (format) {
      case ExportFormat.csv:
        // The byte order mark makes Excel read accents and symbols correctly.
        bytes = utf8.encode('﻿${transactionsToCsv(rows, currency)}');
      case ExportFormat.xlsx:
        final built = buildXlsx(rows: rows, wallets: wallets, currency: currency);
        if (built == null) {
          throw ExportException('Could not create the Excel file.');
        }
        bytes = built;
    }

    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final name = 'money-manager-${now.year}-${two(now.month)}-${two(now.day)}'
        '.${format.extension}';
    final file = await _writeTempFile(name, bytes);
    return ExportResult(file: file, count: transactions.length);
  }

  Future<File> _writeTempFile(String name, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    // Remove earlier exports so old copies of your finances do not pile up.
    try {
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final fileName = entity.uri.pathSegments.last;
        if (fileName.startsWith('money-manager-') &&
            (fileName.endsWith('.csv') || fileName.endsWith('.xlsx'))) {
          entity.deleteSync();
        }
      }
    } catch (_) {
      // Cleaning up is best effort.
    }
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Opens the system share sheet. [origin] is where the sheet points from on
  /// an iPad (it is required there).
  Future<void> share(File file, ExportFormat format, {Rect? origin}) async {
    await Share.shareXFiles(
      [XFile(file.path, mimeType: format.mimeType)],
      subject: 'Money Manager export',
      sharePositionOrigin: origin,
    );
  }
}
