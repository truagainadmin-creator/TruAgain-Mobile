import 'dart:convert';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:truagain/auth/controller/api_controller.dart';
import 'package:truagain/common/app_data.dart';
import 'package:truagain/dean_office/model/credit_report_model.dart';

/// Keeps the credit report on this phone the same as the one in the member's
/// account, so the website and the app show the same report.
class CreditReportStore {
  /// The day-and-time text of the account copy that this phone already shows.
  static const _syncedKey = 'credit_report_synced';

  static DocumentReference<Map<String, dynamic>>? get _record {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('credit_reports').doc(uid);
  }

  /// Saves a new report on the phone and in the member's account.
  static Future<void> save(CreditReportResponse report, String rawText,
      {String filename = ''}) async {
    final today = DateTime.now();
    await _saveOnPhone(report, rawText, today);
    final scores = report.result.scores;
    final issues = report.result.issues.toJson();
    final record = {
      'rawText': rawText,
      'experianScore': scores.experianScore?.toString(),
      'equifaxScore': scores.equifaxScore?.toString(),
      'transunionScore': scores.transunionScore?.toString(),
      ...issues,
      'date': today.toIso8601String().split('T').first,
      'filename': filename,
    };
    final prefs = await SharedPreferences.getInstance();
    try {
      await _record?.set(record);
      await prefs.setString(_syncedKey, _versionOf(record));
    } catch (e) {
      // The next sync sends it again.
      await prefs.remove(_syncedKey);
      log('The credit report was not saved in the account: $e');
    }
  }

  /// Loads the account copy when it is not the one on this phone. Returns true
  /// when the report on this phone changed.
  static Future<bool> sync() async {
    final record = _record;
    if (record == null) return false;
    try {
      final saved = (await record.get()).data();
      final prefs = await SharedPreferences.getInstance();
      final synced = prefs.getString(_syncedKey);
      final local = await APIController.getCreditReportFromSharedPrefs();

      if (local != null && synced == null) {
        // This phone holds a report that the account never received.
        final text = prefs.getStringList('rawTextList')?.join('\n') ?? '';
        await save(
          CreditReportResponse.fromJson(
              jsonDecode(local) as Map<String, dynamic>),
          text,
        );
        return false;
      }
      if (saved == null) {
        if (local == null) return false;
        await _clearPhone(); // Deleted on the website
        return true;
      }
      final version = _versionOf(saved);
      if (synced == version && local != null) return false;

      await _saveOnPhone(
        _reportFrom(saved),
        saved['rawText'] as String? ?? '',
        DateTime.tryParse('${saved['date']}') ?? DateTime.now(),
      );
      await prefs.setString(_syncedKey, version);
      return true;
    } catch (e) {
      log('The credit report was not loaded from the account: $e');
      return false;
    }
  }

  /// Deletes the report from the member's account and from this phone.
  static Future<void> delete() async {
    await _record?.delete();
    await _clearPhone();
  }

  static Future<void> _saveOnPhone(
      CreditReportResponse report, String rawText, DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('credit_report_json', jsonEncode(report.toJson()));
    final scores = report.result.scores;
    await AppData.shared.clearCreditReportData();
    AppData.shared
      ..date = DateFormat('MMMM d').format(date)
      ..rawTextList = [rawText]
      ..transunionScore = scores.transunionScore?.toString()
      ..experianScore = scores.experianScore?.toString()
      ..equifaxScore = scores.equifaxScore?.toString();
    await AppData.shared.saveExtractedText();
    await AppData.shared.saveScores();
  }

  static Future<void> _clearPhone() async {
    await AppData.shared.clearCreditReportData();
    await APIController.clearCreditReportFromSharedPrefs();
    await (await SharedPreferences.getInstance()).remove(_syncedKey);
  }

  static CreditReportResponse _reportFrom(Map<String, dynamic> saved) {
    int? score(String key) => int.tryParse('${saved[key]}');
    return CreditReportResponse(
      result: CreditReportResult(
        scores: CreditScores(
          experianScore: score('experianScore'),
          equifaxScore: score('equifaxScore'),
          transunionScore: score('transunionScore'),
        ),
        issues: CreditIssues.fromJson(saved),
      ),
    );
  }

  static String _versionOf(Map<String, dynamic> record) => [
        record['date'],
        record['experianScore'],
        record['equifaxScore'],
        record['transunionScore'],
        '${record['rawText']}'.length,
        '${record['rawText']}'.hashCode,
      ].join('|');
}
