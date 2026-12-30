import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:truagain/auth/model/User_model.dart';
import 'package:truagain/auth/model/subscription_type.dart';
import 'package:truagain/auth/services/session_check.dart';
import 'package:truagain/common/validators.dart';
import 'package:truagain/frat_houuse/models/comment_changes.dart';
import 'package:truagain/referal/model/referral_models.dart' as referral;

void main() {
  test('email check accepts plus signs and long endings', () {
    for (final email in [
      'a+b@example.com',
      'sam@shop.online',
      'x.y-z@mail.co.uk',
      " o'neil@example.com ",
    ]) {
      expect(isValidEmail(email), isTrue, reason: email);
    }
    for (final email in ['', 'a@b', 'a@@b.com', 'a b@c.com', 'a@b..com', 'a@.com']) {
      expect(isValidEmail(email), isFalse, reason: email);
    }
  });

  test('phone needs its country code', () {
    expect(toInternationalPhone('+1 (555) 000-0000'), '+15550000000');
    expect(toInternationalPhone('555 000 0000'), isNull);
    expect(toInternationalPhone('+1 55'), isNull);
  });

  test('billing period is read from new and old values', () {
    expect(SubscriptionType.fromSaved('months'), SubscriptionType.months);
    expect(SubscriptionType.fromSaved('Monthly plan'), SubscriptionType.months);
    expect(SubscriptionType.fromSaved('annual'), SubscriptionType.years);
    expect(SubscriptionType.fromSaved('Year'), SubscriptionType.years);
    expect(SubscriptionType.fromSaved(''), isNull);
    expect(SubscriptionType.fromSaved(null), isNull);
    expect(SubscriptionType.fromPlanInterval(units: 'months', length: 12),
        SubscriptionType.years);
    expect(SubscriptionType.fromPlanInterval(units: 'years', length: 1),
        SubscriptionType.years);
    expect(SubscriptionType.fromPlanInterval(units: 'months', length: 1),
        SubscriptionType.months);
  });

  test('payout values are read in any letter case and saved like the website', () {
    for (final status in ['pending', 'PENDING', 'Pending']) {
      expect(PayoutStatus.fromString(status), PayoutStatus.pending);
    }
    expect(PayoutStatus.fromString('PAID'), PayoutStatus.paid);
    expect(PayoutStatus.fromString('rejected'), PayoutStatus.rejected);
    expect(PayoutType.fromString('cashPayout'), PayoutType.cashPayout);

    final saved = referral.Payout(
      referrer: 'a',
      referee: 'b',
      referrerName: 'A',
      refereeName: 'B',
      month: 1,
      year: 2027,
      amount: 20,
      type: PayoutType.cashPayout,
      status: PayoutStatus.pending,
    ).toMap();
    expect(saved['status'], 'Pending');
    expect(saved['type'], 'CASH_PAYOUT');
  });

  test('a new member record never holds the SSN', () {
    final record =
        UserModel(id: 'u', name: 'N', email: 'e@example.com', phoneNumber: '1')
            .toMap();
    expect(record.containsKey('SSN'), isFalse);
    // Used by the security rules test.
    // ignore: avoid_print
    print('RECORD ${jsonEncode(record)}');
  });

  test('only a definite refusal signs the member out', () {
    expect(isSessionRejected(FirebaseAuthException(code: 'user-disabled')), isTrue);
    expect(isSessionRejected(FirebaseAuthException(code: 'user-token-expired')), isTrue);
    expect(isSessionRejected(FirebaseAuthException(code: 'network-request-failed')), isFalse);
    expect(isSessionRejected(Exception('timeout')), isFalse);
  });

  test('comment changes keep fields saved by the website', () {
    final comments = copyMaps([
      {
        'id': 'c1',
        'isReviewed': true,
        'likes': ['x'],
        'replies': [
          {'id': 'r1', 'webOnly': 1, 'likes': <String>[]},
        ],
      },
    ]);
    toggleCommentLike(comments, 'c1', 'me');
    toggleReplyLike(comments, 'c1', 'r1', 'me');
    addReplyTo(comments, 'c1', {'id': 'r2'});
    expect(comments.single['likes'], ['x', 'me']);
    expect(comments.single['isReviewed'], isTrue);
    final replies = comments.single['replies'] as List;
    expect(replies, hasLength(2));
    expect(replies.first['webOnly'], 1);
    expect(replies.first['likes'], ['me']);
    toggleCommentLike(comments, 'c1', 'me');
    expect(comments.single['likes'], ['x']);
    expect(() => addReplyTo(comments, 'gone', {'id': 'r'}), throwsStateError);
  });
}
